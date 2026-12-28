// node tools/fx/flipbook.js <frames_dir> <kind> <out.png> [gain]
// 76 frames of a fire (tools/blender/make_fire.py) -> one sheet of 8 x 8, 1024 x 1024, that runs round without a jump: the
// first twelve frames are melted out of the twelve that come after the last one. What is bright is there, what is dark is not:
// the picture's brightness becomes how much of it is seen (the game adds its light to what is behind it).
const fs = require('fs'), path = require('path'), zlib = require('zlib'), { execFileSync } = require('child_process');
const [dir, kind, out, g] = process.argv.slice(2);
const S = 128, N = 64, OVER = 12, GAIN = Number(g || 1);
const raw = execFileSync('ffmpeg', ['-loglevel', 'error', '-i', path.join(dir, kind + '_%04d.png'), '-f', 'rawvideo', '-pix_fmt', 'rgb48le', '-'], { maxBuffer: 1 << 30 });
const px = new Uint16Array(raw.buffer, raw.byteOffset, raw.length / 2), size = S * S * 3, have = Math.floor(px.length / size);
if (have < N + OVER) throw new Error('only ' + have + ' frames');
const sm = t => t * t * (3 - 2 * t);
const sheet = Buffer.alloc(1024 * 1024 * 4);
let top = 0;
for (let i = 0; i < N; i++) {
  const k = i < OVER ? sm(i / OVER) : 1, a = i * size, b = (N + i) * size;
  const ox = (i % 8) * S, oy = Math.floor(i / 8) * S;
  for (let y = 0; y < S; y++) for (let x = 0; x < S; x++) {
    const p = (y * S + x) * 3, c = [0, 0, 0];
    for (let j = 0; j < 3; j++) c[j] = ((px[a + p + j] * k + (k < 1 ? px[b + p + j] * (1 - k) : 0)) / 65535) * GAIN;
    const m = Math.max(c[0], c[1], c[2]);
    top = Math.max(top, m);
    // nothing touches the edge of its own square: the next square would shine through
    const edge = Math.min(1, Math.min(x, S - 1 - x, y, S - 1 - y) / 4);
    const al = Math.min(1, Math.pow(Math.min(1, m), 0.85)) * edge, q = ((oy + y) * 1024 + ox + x) * 4;
    const over = Math.max(1, m);
    for (let j = 0; j < 3; j++) sheet[q + j] = m > 0.002 ? Math.round(255 * Math.min(1, c[j] / Math.max(m, 0.001) * (0.55 + 0.45 * Math.min(1, m)) * Math.min(1, over))) : [255, 90, 20][j];
    sheet[q + 3] = Math.round(255 * al);
  }
}
const crcT = []; for (let n = 0; n < 256; n++) { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; crcT[n] = c >>> 0; }
const crc = b => { let c = 0xffffffff; for (const v of b) c = crcT[(c ^ v) & 255] ^ (c >>> 8); return (c ^ 0xffffffff) >>> 0; };
const chunk = (t, d) => { const l = Buffer.alloc(4); l.writeUInt32BE(d.length); const td = Buffer.concat([Buffer.from(t), d]); const c = Buffer.alloc(4); c.writeUInt32BE(crc(td)); return Buffer.concat([l, td, c]); };
const rows = Buffer.alloc((1024 * 4 + 1) * 1024); for (let y = 0; y < 1024; y++) sheet.copy(rows, y * 4097 + 1, y * 4096, (y + 1) * 4096);
const head = Buffer.alloc(13); head.writeUInt32BE(1024, 0); head.writeUInt32BE(1024, 4); head[8] = 8; head[9] = 6;
fs.mkdirSync(path.dirname(out), { recursive: true });
fs.writeFileSync(out, Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', head), chunk('IDAT', zlib.deflateSync(rows, { level: 9 })), chunk('IEND', Buffer.alloc(0))]));
console.log(out, have, 'frames, brightest', top.toFixed(2));
