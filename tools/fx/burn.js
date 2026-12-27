// node tools/fx/burn.js <out_dir>
// Two pictures of burning fat spilled on the ground, from nothing but noise (no library, no outside picture):
//   burn_char.png   what is left: black earth with a ragged edge            (a Decal)
//   burn_glow.png   what burns in it: veins and pools of embers, no ground   (a SurfaceGui that no light touches)
// It runs from the bottom edge (the lip of the cauldron) to the top. Used by Client/Controllers/WorksController.
const fs = require('fs'), path = require('path'), zlib = require('zlib');
const out = process.argv[2] || '.';
const W = 512, H = 768;
function hash(x, y, s) { let h = (x * 374761393 + y * 668265263 + s * 974711) | 0; h = Math.imul(h ^ (h >>> 13), 1274126177); return ((h ^ (h >>> 16)) >>> 0) / 4294967295; }
const sm = t => t * t * (3 - 2 * t);
function noise(x, y, s) { const i = Math.floor(x), j = Math.floor(y), u = sm(x - i), v = sm(y - j); const a = hash(i, j, s), b = hash(i + 1, j, s), c = hash(i, j + 1, s), d = hash(i + 1, j + 1, s); return a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v; }
function fbm(x, y, s, n = 5) { let r = 0, a = 0.5, f = 1; for (let i = 0; i < n; i++) { r += a * noise(x * f, y * f, s + i * 17); a *= 0.5; f *= 2.03; } return r / (1 - Math.pow(0.5, n)); }
const step = (a, b, x) => { const t = Math.min(1, Math.max(0, (x - a) / (b - a))); return sm(t); };
function png(file, px) {
  const crcT = []; for (let n = 0; n < 256; n++) { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; crcT[n] = c >>> 0; }
  const crc = b => { let c = 0xffffffff; for (const v of b) c = crcT[(c ^ v) & 255] ^ (c >>> 8); return (c ^ 0xffffffff) >>> 0; };
  const chunk = (t, d) => { const l = Buffer.alloc(4); l.writeUInt32BE(d.length); const td = Buffer.concat([Buffer.from(t), d]); const c = Buffer.alloc(4); c.writeUInt32BE(crc(td)); return Buffer.concat([l, td, c]); };
  const raw = Buffer.alloc((W * 4 + 1) * H); for (let y = 0; y < H; y++) px.copy(raw, y * (W * 4 + 1) + 1, y * W * 4, (y + 1) * W * 4);
  const head = Buffer.alloc(13); head.writeUInt32BE(W, 0); head.writeUInt32BE(H, 4); head[8] = 8; head[9] = 6;
  fs.writeFileSync(file, Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', head), chunk('IDAT', zlib.deflateSync(raw, { level: 9 })), chunk('IEND', Buffer.alloc(0))]));
}
const char = Buffer.alloc(W * H * 4), glow = Buffer.alloc(W * H * 4);
for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
  const u = (x / W - 0.5) * 2, v = 1 - y / H; // v: 0 at the lip, 1 at the far end
  // how wide it lies at this length: narrow at the lip, a broad pool, fingers at the end
  const wide = 0.34 + 0.44 * step(0, 0.42, v) - 0.3 * step(0.72, 1, v);
  const ragged = (fbm(x / 92, y / 92, 3) - 0.5) * 0.62 + (fbm(x / 26, y / 26, 9) - 0.5) * 0.2;
  const ends = Math.min(step(0, 0.06, v), 1);
  const reach = 0.86 + (fbm(x / 60, 4.2, 21) - 0.5) * 0.5;
  let d = wide + ragged - Math.abs(u); // > 0: inside
  d = Math.min(d, (reach - v) * 1.6 + ragged * 0.4);
  const i = (y * W + x) * 4;
  const a = step(-0.02, 0.14, d) * ends;
  const soot = 14 + 22 * fbm(x / 9, y / 9, 41);
  char[i] = soot * 1.1; char[i + 1] = soot * 0.92; char[i + 2] = soot * 0.8; char[i + 3] = Math.round(255 * Math.min(1, a * (0.7 + 0.3 * fbm(x / 40, y / 40, 55))));
  // embers: the thin bright lines where two noises meet, and pools of them
  const n1 = Math.abs(fbm(x / 44, y / 44, 71) - 0.5) * 2, n2 = Math.abs(fbm(x / 19, y / 19, 83) - 0.5) * 2;
  const vein = Math.pow(1 - Math.min(1, n1 * 5.5), 2) + 0.55 * Math.pow(1 - Math.min(1, n2 * 5), 2);
  const pool = step(0.52, 0.72, fbm(x / 74, y / 74, 97)) * 0.75;
  const inside = step(0.02, 0.26, d) * ends;
  const e = Math.min(1, (vein + pool) * inside), hot = Math.min(1, e * e * 1.25);
  glow[i] = 255; glow[i + 1] = Math.round(70 + 130 * hot); glow[i + 2] = Math.round(14 + 58 * hot * hot); glow[i + 3] = Math.round(255 * Math.min(1, e));
}
fs.mkdirSync(out, { recursive: true });
png(path.join(out, 'burn_char.png'), char); png(path.join(out, 'burn_glow.png'), glow);
console.log('burn_char.png burn_glow.png', W, H);
