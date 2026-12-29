/*
 steady.js - looks through the pictures of a shot for what an eye would see as a jump: light that is there in one picture and gone in the
 next, a picture drawn twice, a picture that is black or missing.
   node tools/film/steady.js <folder of a shot> [more folders...]
 Every picture is cut into 16 x 9 fields; a field "jumps" when its light in one picture is far from the middle of the two beside it.
*/
const fs = require('fs'), path = require('path'), zlib = require('zlib');

function png(file) {
	const b = fs.readFileSync(file); let p = 8, w = 0, h = 0, ch = 3; const d = [];
	while (p < b.length) {
		const n = b.readUInt32BE(p), t = b.toString('latin1', p + 4, p + 8);
		if (t === 'IHDR') { w = b.readUInt32BE(p + 8); h = b.readUInt32BE(p + 12); if (b[p + 16] !== 8 || b[p + 20]) throw new Error('only plain 8 bit: ' + file); ch = { 0: 1, 2: 3, 6: 4 }[b[p + 17]]; }
		if (t === 'IDAT') d.push(b.subarray(p + 8, p + 8 + n));
		p += 12 + n;
	}
	const raw = zlib.inflateSync(Buffer.concat(d)), row = w * ch, out = Buffer.allocUnsafe(row * h);
	for (let y = 0, i = 0; y < h; y++) {
		const f = raw[i++], o = y * row;
		for (let x = 0; x < row; x++) {
			const a = x >= ch ? out[o + x - ch] : 0, u = y ? out[o - row + x] : 0, c = x >= ch && y ? out[o - row + x - ch] : 0; let v = raw[i++];
			if (f === 1) v += a; else if (f === 2) v += u; else if (f === 3) v += (a + u) >> 1; else if (f === 4) { const q = a + u - c, pa = Math.abs(q - a), pb = Math.abs(q - u), pc = Math.abs(q - c); v += pa <= pb && pa <= pc ? a : pb <= pc ? u : c; }
			out[o + x] = v;
		}
	}
	return { w, h, ch, px: out };
}

const NX = 16, NY = 9;
for (const dir of process.argv.slice(2)) {
	const files = fs.readdirSync(dir).filter((f) => /^\d+\.png$/.test(f)).sort(), rows = [], move = []; let last = null;
	for (const f of files) {
		const { w, h, ch, px } = png(path.join(dir, f)), s = new Float64Array(NX * NY), n = new Float64Array(NX * NY), small = new Float32Array(Math.ceil(w / 4) * Math.ceil(h / 4)); let k = 0;
		for (let y = 0; y < h; y += 4) for (let x = 0; x < w; x += 4) { const i = (y * w + x) * ch, l = 0.2126 * px[i] + 0.7152 * px[i + 1] + 0.0722 * px[i + 2], c = Math.floor(y * NY / h) * NX + Math.floor(x * NX / w); s[c] += l; n[c]++; small[k++] = l; }
		rows.push(s.map((v, i) => v / n[i]));
		if (last) { let d = 0; for (let i = 0; i < small.length; i++) d += Math.abs(small[i] - last[i]); move.push(d / small.length); } last = small;
	}
	const mean = rows.map((r) => r.reduce((a, b) => a + b, 0) / r.length), jumps = [];
	for (let t = 1; t < rows.length - 1; t++) { let worst = 0, at = 0; for (let c = 0; c < NX * NY; c++) { const j = Math.abs(rows[t][c] - (rows[t - 1][c] + rows[t + 1][c]) / 2); if (j > worst) { worst = j; at = c; } } jumps.push([worst, t, at]); }
	jumps.sort((a, b) => b[0] - a[0]);
	const twice = move.map((m, i) => [m, i + 1]).filter(([m]) => m < 0.02).map(([, i]) => i), holes = files.filter((f, i) => i && +f.slice(0, -4) !== +files[i - 1].slice(0, -4) + 1);
	console.log(path.basename(dir).padEnd(9), String(files.length).padStart(4), 'pictures; light', Math.min(...mean).toFixed(1), 'to', Math.max(...mean).toFixed(1), '; change from one to the next', (move.reduce((a, b) => a + b, 0) / move.length).toFixed(2), 'most', Math.max(...move).toFixed(2),
		'; jumps', jumps.slice(0, 5).map(([v, t, c]) => `${v.toFixed(1)}@${+files[t].slice(0, -4)}(${c % NX},${Math.floor(c / NX)})`).join(' '), twice.length ? '; the same twice: ' + twice.length + ' (' + twice.slice(0, 6) + ')' : '', holes.length ? '; missing before ' + holes.slice(0, 5) : '');
}
