// node tools/fx/skies.js <out_dir> [name]
// The two skies our films are played under, from nothing but noise (docs/systems/Films.md):
//   sky_night_side.png, sky_night_up.png   a clear winter night: the Milky Way, star dust, a breath of blue over the land
//   sky_dusk_side.png,  sky_dusk_up.png    the last light: long streaks of cloud lit from below
// A quarter of the sky is made and goes round four times: so one picture serves all four sides, and the one above fits all
// of them whichever way the engine turns it. (Nobody in the films ever sees more than one side of it at once.)
const fs = require('fs'), path = require('path'), zlib = require('zlib');
const out = process.argv[2] || '.', only = process.argv[3]; fs.mkdirSync(out, { recursive: true });
const N = 1024, PI = Math.PI, Q = PI / 2;
function hash(x, y, s) { let h = (x * 374761393 + y * 668265263 + s * 974711) | 0; h = Math.imul(h ^ (h >>> 13), 1274126177); return ((h ^ (h >>> 16)) >>> 0) / 4294967295; }
const sm = t => t * t * (3 - 2 * t), clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x));
const step = (a, b, x) => sm(clamp((x - a) / (b - a)));
function noise(x, y, s, wrap) { const w = i => wrap ? ((i % wrap) + wrap) % wrap : i; const i = Math.floor(x), j = Math.floor(y), u = sm(x - i), v = sm(y - j); const a = hash(w(i), j, s), b = hash(w(i + 1), j, s), c = hash(w(i), j + 1, s), d = hash(w(i + 1), j + 1, s); return a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v; }
const crcT = []; for (let n = 0; n < 256; n++) { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; crcT[n] = c >>> 0; }
const crc = b => { let c = 0xffffffff; for (const v of b) c = crcT[(c ^ v) & 255] ^ (c >>> 8); return (c ^ 0xffffffff) >>> 0; };
const chunk = (t, d) => { const l = Buffer.alloc(4); l.writeUInt32BE(d.length); const td = Buffer.concat([Buffer.from(t), d]); const c = Buffer.alloc(4); c.writeUInt32BE(crc(td)); return Buffer.concat([l, td, c]); };
function save(name, px) {
  const rows = Buffer.alloc((N * 3 + 1) * N);
  // (a breath of noise under one step of colour, or a dark sky shows its steps)
  for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) for (let j = 0; j < 3; j++) rows[y * (N * 3 + 1) + 1 + x * 3 + j] = Math.floor(clamp(px[(y * N + x) * 3 + j], 0, 0.9999) * 255 + hash(x, y, 77 + j));
  const head = Buffer.alloc(13); head.writeUInt32BE(N, 0); head.writeUInt32BE(N, 4); head[8] = 8; head[9] = 2;
  fs.writeFileSync(path.join(out, name), Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', head), chunk('IDAT', zlib.deflateSync(rows, { level: 9 })), chunk('IEND', Buffer.alloc(0))]));
  console.log(name);
}
const mix = (a, b, k) => a.map((v, i) => v + (b[i] - v) * k);
const ramp = (stops, x) => { for (let i = 1; i < stops.length; i++) if (x < stops[i][0]) return mix(stops[i - 1][1], stops[i][1], step(stops[i - 1][0], stops[i][0], x)); return stops[stops.length - 1][1]; };
const rgb = (r, g, b) => [r / 255, g / 255, b / 255];

// where a point of the sky is: a (0..1 through its quarter), e (its height, degrees), p,q (seen from below: for what is overhead)
const spot = (x, y, z) => { const l = Math.hypot(x, y, z); const az = Math.atan2(x, -z); const a = (((az + Q / 2) % Q) + Q) % Q / Q; const r = 1 - y / l; const flat = Math.sqrt(Math.max(0, 2 * r)); return { a, e: Math.asin(y / l) * 180 / PI, p: flat * Math.sin(az), q: -flat * Math.cos(az) }; };
const side = (x, y) => spot((x + 0.5) / N * 2 - 1, 1 - (y + 0.5) / N * 2, -1);
const up = (x, y) => spot((x + 0.5) / N * 2 - 1, 1, 1 - (y + 0.5) / N * 2); // seen from below
// noise that goes round four times. Low down it is told by the compass, overhead by the plain (or it would all run into one point)
function field(s, wide, high, seed, octaves, shear = 0) {
  let low = 0, top = 0, k = 1, sum = 0;
  const t = step(38, 62, s.e);
  for (let o = 0; o < octaves; o++) {
    const f = 1 << o;
    if (t < 1) low += k * noise(s.a * wide * f + shear * s.e / 90 * wide * f, s.e / 90 * high * f, seed + o, wide * f);
    if (t > 0) { const g = Math.min(wide, high) * 0.75 * f; top += k * (noise(s.p * g + 50, s.q * g + 50, seed + o) + noise(-s.q * g + 50, s.p * g + 50, seed + o) + noise(-s.p * g + 50, -s.q * g + 50, seed + o) + noise(s.q * g + 50, -s.p * g + 50, seed + o) - 2) * 0.62 + k * 0.5 - k * 0; }
    sum += k; k *= 0.5;
  }
  return (low * (1 - t) + top * t) / sum;
}
function paint(face, at) { const px = new Float32Array(N * N * 3); for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) { const c = at(face(x, y)); px.set(c, (y * N + x) * 3); } return px; }

// ---------------------------------------------------------------- night
if (!only || only === 'night') {
  const way = s => { // how much of the Milky Way is here: it climbs from one side of the picture to the other
    const d = s.e - (2 + 54 * s.a) + (field(s, 6, 8, 11, 3) - 0.5) * 13;
    s.d = d;
    return Math.exp(-Math.pow(d / 10.5, 2)) * step(0, 0.16, s.a) * (1 - step(0.84, 1, s.a));
  };
  const sky = s => {
    const e = Math.max(0, s.e);
    let c = ramp([[0, rgb(34, 50, 78)], [9, rgb(22, 35, 62)], [28, rgb(12, 21, 43)], [60, rgb(7, 12, 28)], [90, rgb(5, 9, 22)]], e);
    const w = way(s), body = field(s, 12, 17, 21, 5), rift = field(s, 9, 12, 41, 5);
    const glow = w * clamp(0.36 + 1.7 * (body - 0.36));
    // the dark lane down the middle of it, never whole
    const lane = Math.exp(-Math.pow((s.d - 1.5 + (rift - 0.5) * 17) / 2.7, 2)) * step(0.36, 0.56, field(s, 7, 9, 91, 4)) * step(0.2, 0.7, w);
    c = mix(c, rgb(96, 110, 152), clamp(glow * 0.66));
    c = mix(c, rgb(164, 144, 146), clamp(Math.pow(glow, 2.2) * 0.55));
    c = mix(c, rgb(12, 17, 33), lane * 0.72);
    const thin = field(s, 5, 7, 61, 4); c = mix(c, rgb(30, 52, 84), clamp((thin - 0.5) * 0.7) * (1 - step(45, 80, e))); // a breath of high cloud
    return s.e < 0 ? mix(c, rgb(20, 30, 50), clamp(-s.e / 20)) : c;
  };
  // the stars themselves: the same quarter, four times
  let seed = 7717; const rnd = () => ((seed = (seed * 48271) % 2147483647), seed / 2147483647);
  const stars = [];
  for (let n = 0; n < 15000; n++) {
    const y = rnd(), a = rnd(), s = { a, e: Math.asin(y) * 180 / PI, p: 0, q: 0 };
    const w = s.e < 64 ? way({ ...s, p: 0, q: 0 }) : 0;
    if (rnd() > 0.2 + 0.8 * w) continue;
    const big = Math.pow(rnd(), 14), hue = rnd();
    stars.push({ a, e: s.e, k: (0.07 + 0.42 * Math.pow(rnd(), 3) + 1.1 * big) * step(1, 12, s.e), r: 0.52 + 0.7 * big, c: hue < 0.2 ? [1, 0.82, 0.66] : hue < 0.6 ? [0.78, 0.87, 1] : [1, 0.98, 0.95], g: big > 0.55 ? 1 : 0 });
  }
  const put = (px, project) => { for (const s of stars) for (let n = 0; n < 4; n++) {
    const az = (s.a - 0.5 + n) * Q, e = s.e * PI / 180, d = [Math.sin(az) * Math.cos(e), Math.sin(e), -Math.cos(az) * Math.cos(e)];
    const at = project(d); if (!at) continue; const [cx, cy] = at; const R = s.g ? 9 : 3;
    for (let y = Math.floor(cy - R); y <= cy + R; y++) for (let x = Math.floor(cx - R); x <= cx + R; x++) { if (x < 0 || y < 0 || x >= N || y >= N) continue; const q = (x + 0.5 - cx) ** 2 + (y + 0.5 - cy) ** 2; const k = s.k * (Math.exp(-q / (s.r * s.r)) + (s.g ? 0.1 * Math.exp(-q / 14) : 0)); for (let j = 0; j < 3; j++) px[(y * N + x) * 3 + j] += k * s.c[j]; }
  } };
  const a = paint(side, sky); put(a, d => d[2] < -0.3 ? [(d[0] / -d[2] + 1) / 2 * N, (1 - d[1] / -d[2]) / 2 * N] : null); save('sky_night_side.png', a);
  const b = paint(up, sky); put(b, d => d[1] > 0.3 ? [(d[0] / d[1] + 1) / 2 * N, (1 - d[2] / d[1]) / 2 * N] : null); save('sky_night_up.png', b);
}

// ---------------------------------------------------------------- the last light
if (!only || only === 'dusk') {
  const sky = s => {
    const e = Math.max(0, s.e);
    let c = ramp([[0, rgb(236, 172, 118)], [5, rgb(226, 146, 112)], [13, rgb(182, 122, 128)], [26, rgb(116, 104, 142)], [48, rgb(66, 78, 122)], [90, rgb(40, 52, 92)]], e);
    const lie = step(2, 9, e) * (1 - step(44, 74, e));
    const big = field(s, 2, 9, 211, 3);
    const cloud = h => { const o = { a: s.a, e: s.e + h, p: s.p * (1 - h / 90), q: s.q * (1 - h / 90) }; return clamp((field(o, 3, 22, 131, 5, 0.12) * 0.76 + field(o, 9, 44, 171, 4, 0.12) * 0.24 - 0.46 + (big - 0.5) * 0.55) * 2.9) * lie; };
    const thick = lie > 0 ? cloud(0) : 0, over = lie > 0 ? cloud(1.5) : 0;
    // the light comes from under them: the hem burns, the back is grey
    const edge = clamp(0.16 + (over - thick) * 2.6 + (thick < 0.3 ? 0.22 : 0) * step(0.02, 0.2, thick));
    const body = ramp([[0, rgb(160, 104, 104)], [16, rgb(116, 90, 112)], [40, rgb(70, 72, 106)]], e), lit = ramp([[0, rgb(255, 206, 142)], [12, rgb(255, 168, 122)], [28, rgb(226, 140, 142)], [48, rgb(140, 118, 156)]], e);
    c = mix(c, body, step(0.1, 0.95, thick) * 0.7);
    c = mix(c, lit, edge * step(0, 0.3, thick) * 0.85);
    return s.e < 0 ? mix(c, rgb(150, 124, 128), clamp(-s.e / 16)) : c;
  };
  save('sky_dusk_side.png', paint(side, sky)); save('sky_dusk_up.png', paint(up, sky));
}
