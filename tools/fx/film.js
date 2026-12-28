// node tools/fx/film.js <out_dir>
// The small pictures our films are finished with, from nothing but noise and strokes (docs/systems/Films.md):
//   aurora.png     a curtain of northern light: fine upright rays, bright at the hem, violet at the top (a Beam)
//   veil.png       the dark corners of an old lens (over the whole screen)
//   grain.png      the grain of the film itself, tiles
//   dust.png       hairs and specks of an old reel, tiles
//   soft.png       a round soft spot: a snowflake or a spark that is out of focus
//   glow.png       what a flame makes of the dark round it: no edge anywhere, and a little noise, so that no rings are seen
const fs = require('fs'), path = require('path'), zlib = require('zlib');
const out = process.argv[2] || '.'; fs.mkdirSync(out, { recursive: true });
function hash(x, y, s) { let h = (x * 374761393 + y * 668265263 + s * 974711) | 0; h = Math.imul(h ^ (h >>> 13), 1274126177); return ((h ^ (h >>> 16)) >>> 0) / 4294967295; }
const sm = t => t * t * (3 - 2 * t), clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x));
const step = (a, b, x) => sm(clamp((x - a) / (b - a)));
function noise(x, y, s, wrap) { const w = i => wrap ? ((i % wrap) + wrap) % wrap : i; const i = Math.floor(x), j = Math.floor(y), u = sm(x - i), v = sm(y - j); const a = hash(w(i), j, s), b = hash(w(i + 1), j, s), c = hash(w(i), j + 1, s), d = hash(w(i + 1), j + 1, s); return a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v; }
const crcT = []; for (let n = 0; n < 256; n++) { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; crcT[n] = c >>> 0; }
const crc = b => { let c = 0xffffffff; for (const v of b) c = crcT[(c ^ v) & 255] ^ (c >>> 8); return (c ^ 0xffffffff) >>> 0; };
const chunk = (t, d) => { const l = Buffer.alloc(4); l.writeUInt32BE(d.length); const td = Buffer.concat([Buffer.from(t), d]); const c = Buffer.alloc(4); c.writeUInt32BE(crc(td)); return Buffer.concat([l, td, c]); };
function save(name, W, H, at) {
  const rows = Buffer.alloc((W * 4 + 1) * H);
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) { const c = at(x, y), q = y * (W * 4 + 1) + 1 + x * 4; for (let j = 0; j < 4; j++) rows[q + j] = Math.round(clamp(c[j]) * 255); }
  const head = Buffer.alloc(13); head.writeUInt32BE(W, 0); head.writeUInt32BE(H, 4); head[8] = 8; head[9] = 6;
  fs.writeFileSync(path.join(out, name), Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', head), chunk('IDAT', zlib.deflateSync(rows, { level: 9 })), chunk('IEND', Buffer.alloc(0))]));
  console.log(name);
}
const mix = (a, b, k) => a.map((v, i) => v + (b[i] - v) * k);
// a beam lays its picture's Y along the curtain and its X from one edge to the other. The rays are uneven in length.
save('aurora.png', 256, 1024, (x, y) => {
  const u = y / 1024, v = x / 255; // v 0 at the hem
  const ray = 0.45 * noise(u * 26, 0, 3, 26) + 0.35 * noise(u * 71, 0, 7, 71) + 0.2 * noise(u * 190, 0, 11, 190);
  const high = 0.5 + 0.5 * noise(u * 9, 0, 19, 9) * (0.5 + 0.5 * noise(u * 34, 0, 23, 34)) + 0.12 * noise(u * 120, 0, 29, 120);
  const fall = Math.pow(clamp(1 - v / high), 1.15);
  const hem = step(0, 0.05 + 0.05 * noise(u * 13, 0, 31, 13), v);
  const a = hem * fall * (0.35 + 0.9 * ray);
  const col = mix(mix([0.42, 1, 0.66], [0.2, 0.86, 0.72], step(0.1, 0.4, v)), [0.55, 0.35, 0.95], step(0.35, 0.9, v));
  return [...col, clamp(a)];
});
save('veil.png', 512, 288, (x, y) => {
  const dx = (x / 511 - 0.5) * 2, dy = (y / 287 - 0.5) * 2, d = Math.sqrt(dx * dx * 0.82 + dy * dy * 0.72);
  return [0, 0, 0, 0.78 * step(0.55, 1.32, d) + (hash(x, y, 5) - 0.5) / 255];
});
save('grain.png', 256, 256, (x, y) => {
  // two sizes of grain, wrapped at the edge; light grains and dark ones
  const n = 0.6 * hash(x, y, 1) + 0.4 * noise(x / 2, y / 2, 2, 128);
  const v = (n - 0.5) * 2; return [v > 0 ? 1 : 0, v > 0 ? 1 : 0, v > 0 ? 1 : 0, Math.pow(Math.abs(v), 1.3) * 0.9];
});
{ // hairs, specks and one long scratch
  const W = 512, H = 512, ink = new Float32Array(W * H); let s = 91; const rnd = () => ((s = (s * 48271) % 2147483647), s / 2147483647);
  const dot = (x, y, r, a) => { for (let j = Math.floor(y - r - 1); j <= y + r + 1; j++) for (let i = Math.floor(x - r - 1); i <= x + r + 1; i++) { const d = Math.hypot(i - x, j - y), k = clamp(r + 0.7 - d) * a, q = (((j % H) + H) % H) * W + (((i % W) + W) % W); ink[q] = Math.max(ink[q], k); } };
  for (let n = 0; n < 46; n++) dot(rnd() * W, rnd() * H, 0.4 + rnd() * rnd() * 2.4, 0.4 + rnd() * 0.6);
  for (let n = 0; n < 7; n++) { let x = rnd() * W, y = rnd() * H, a = rnd() * 6.28, b = (rnd() - 0.5) * 0.12; for (let i = 0; i < 40 + rnd() * 70; i++) { dot(x, y, 0.55, 0.75); x += Math.cos(a); y += Math.sin(a); a += b + (rnd() - 0.5) * 0.12; } }
  let x = 371; for (let y = 0; y < H; y++) { x += (rnd() - 0.5) * 0.5; if (noise(y / 40, 0, 9) > 0.35) dot(x, y, 0.35, 0.5); }
  save('dust.png', W, H, (x, y) => [1, 0.97, 0.9, ink[y * W + x]]);
}
save('soft.png', 128, 128, (x, y) => { const d = Math.hypot(x - 63.5, y - 63.5) / 63.5; const a = d < 0.62 ? 0.86 + 0.14 * step(0.3, 0.62, d) : 1 - step(0.62, 0.98, d); return [1, 1, 1, a]; });
save('glow.png', 512, 512, (x, y) => {
  const d = Math.hypot(x - 255.5, y - 255.5) / 255.5; if (d >= 1) return [1, 1, 1, 0];
  const a = (0.42 * Math.exp(-Math.pow(d / 0.17, 2)) + 0.58 * Math.pow(1 - d, 2.3)) * step(1, 0.86, d);
  return [1, 1, 1, clamp(a + (hash(x, y, 41) - 0.5) * 2.4 / 255 * step(0, 0.03, a))];
});
// candle.png: one still flame, near enough to be looked at: blue at the root, dark round the wick, a pale heart, a soft edge
save('candle.png', 128, 256, (x, y) => {
  const v = 1 - (y + 0.5) / 256, u = (x + 0.5 - 64) / 64; // v 0 at the wick
  const f = clamp((v - 0.03) / 0.94), w = 0.66 * Math.pow(f, 0.5) * Math.pow(1 - f, 0.62) * 1.55;
  if (f <= 0 || f >= 1) return [1, 0.6, 0.2, 0];
  const d = 1 - Math.abs(u) / Math.max(0.001, w), body = step(0, 0.42, d), heart = step(0.12, 0.8, d) * step(0.06, 0.34, f) * (1 - step(0.72, 1, f));
  const root = 1 - step(0.02, 0.2, f), wick = step(0.2, 0.9, d) * (1 - step(0.08, 0.26, f));
  let c = mix([1, 0.4, 0.09], [1, 0.72, 0.28], body); c = mix(c, [1, 0.95, 0.76], heart); c = mix(c, [0.25, 0.4, 1], root * 0.8);
  return [...c, clamp(body * (0.95 - 0.5 * wick) * (1 - 0.55 * root))];
});
// leaf.png: one dry leaf, pale (the wind gives it its colour), with its ribs, and curled a little at one side
save('leaf.png', 128, 128, (x, y) => {
  const a = Math.PI / 4, u0 = (x - 63.5) / 60, v0 = (y - 63.5) / 60, u = u0 * Math.cos(a) - v0 * Math.sin(a), v = u0 * Math.sin(a) + v0 * Math.cos(a); // v along the leaf
  const k = (v + 1) / 2; if (k <= 0 || k >= 1) return Math.abs(u) < 0.03 && k >= 1 && k < 1.12 ? [0.6, 0.55, 0.5, 1] : [1, 1, 1, 0];
  const w = 0.5 * Math.pow(Math.sin(Math.PI * Math.pow(k, 0.8)), 0.9) + 0.03 * Math.sin(v * 38), d = 1 - Math.abs(u) / Math.max(w, 0.001);
  const rib = Math.abs(u) < 0.022 ? 0.35 : 0, side = Math.abs(((v * 5.5 + Math.abs(u) * 2.6) % 1 + 1) % 1 - 0.5) < 0.06 ? 0.16 : 0;
  const l = clamp(0.95 - rib - side - 0.25 * step(-0.1, 0.5, u) - 0.12 * noise(x / 9, y / 9, 5)); return [l, l, l, step(0, 0.09, d)];
});
