'use strict';
/*
	strip.js - single pictures out of a video that Studio's own tool has recorded in Play, laid side by side.

		node tools/play/strip.js <video.mp4> <out.png> [from=0] [to=5] [every=0.25] [cols=4] [wide=640] [cut=x,y,w,h (parts of the picture, 0..1)]

	Nothing but Chrome is needed: it is started without a window, plays the file and draws each moment on a canvas.
*/
const fs = require('node:fs');
const http = require('node:http');
const os = require('node:os');
const path = require('node:path');
const { spawn } = require('node:child_process');

const [video, out, ...rest] = process.argv.slice(2);
const o = Object.fromEntries(rest.map((a) => { const i = a.indexOf('='); return [a.slice(0, i), a.slice(i + 1)]; }));
const num = (k, v) => (o[k] === undefined ? v : Number(o[k]));
const [from, to, every, cols, wide] = [num('from', 0), num('to', 5), num('every', 0.25), num('cols', 4), num('wide', 640)];
const cut = (o.cut || '0,0,1,1').split(',').map(Number);
const chrome = ['C:/Program Files/Google/Chrome/Application/chrome.exe', 'C:/Program Files (x86)/Google/Chrome/Application/chrome.exe', 'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe'].find((p) => fs.existsSync(p));

const PAGE = `<body><script>
async function strip(from, to, every, cols, wide, cut) {
	const v = document.createElement('video');
	v.muted = true; v.preload = 'auto'; v.src = '/video';
	await new Promise((ok, no) => { v.onloadeddata = ok; v.onerror = () => no(new Error('the video cannot be read')); });
	const times = [];
	for (let t = from; t <= Math.min(to, v.duration - 0.02) + 1e-6; t += every) times.push(t);
	const W = v.videoWidth * cut[2], H = v.videoHeight * cut[3], h = Math.round(wide * H / W), rows = Math.ceil(times.length / cols);
	const c = document.createElement('canvas');
	c.width = cols * (wide + 4) + 4; c.height = rows * (h + 4) + 4;
	const x = c.getContext('2d');
	x.fillStyle = '#333'; x.fillRect(0, 0, c.width, c.height);
	x.font = 'bold ' + Math.round(wide / 26) + 'px sans-serif';
	for (let i = 0; i < times.length; i++) {
		await new Promise((ok) => { v.onseeked = ok; v.currentTime = times[i]; });
		const px = 4 + (i % cols) * (wide + 4), py = 4 + Math.floor(i / cols) * (h + 4);
		x.drawImage(v, v.videoWidth * cut[0], v.videoHeight * cut[1], W, H, px, py, wide, h);
		x.fillStyle = '#ffd278'; x.fillText(times[i].toFixed(2), px + 6, py + Math.round(wide / 24));
	}
	return JSON.stringify({ long: v.duration, size: [v.videoWidth, v.videoHeight], n: times.length, png: c.toDataURL('image/' + (${JSON.stringify(out)}.endsWith('.jpg') ? 'jpeg' : 'png'), 0.85) });
}
</script></body>`;

const server = http.createServer((q, r) => {
	if (q.url !== '/video') { r.writeHead(200, { 'content-type': 'text/html' }); r.end(PAGE); return; }
	const size = fs.statSync(video).size, m = /bytes=(\d+)-(\d*)/.exec(q.headers.range || ''), a = m ? Number(m[1]) : 0, b = m && m[2] ? Number(m[2]) : size - 1;
	r.writeHead(m ? 206 : 200, { 'content-type': 'video/mp4', 'accept-ranges': 'bytes', 'content-length': b - a + 1, ...(m ? { 'content-range': `bytes ${a}-${b}/${size}` } : {}) });
	fs.createReadStream(video, { start: a, end: b }).pipe(r);
});
server.listen(0, '127.0.0.1', async () => {
	const home = fs.mkdtempSync(path.join(os.tmpdir(), 'tlk_strip_'));
	const child = spawn(chrome, ['--headless=new', '--disable-gpu', '--no-first-run', '--remote-debugging-port=0', `--user-data-dir=${home}`, `http://127.0.0.1:${server.address().port}/`], { stdio: ['ignore', 'ignore', 'pipe'] });
	const end = (code) => { child.kill(); server.close(); setTimeout(() => { try { fs.rmSync(home, { recursive: true, force: true }); } catch { /* Chrome still holds it: the system empties its temporary folder */ } process.exit(code); }, 400); };
	setTimeout(() => { console.log('Chrome did not answer in 60 s'); end(1); }, 60000).unref();
	try {
		const port = await new Promise((ok) => { let s = ''; child.stderr.on('data', (d) => { s += d; const m = /ws:\/\/127\.0\.0\.1:(\d+)\//.exec(s); if (m) ok(Number(m[1])); }); });
		let page;
		for (let i = 0; i < 50 && !page; i++) { page = (await (await fetch(`http://127.0.0.1:${port}/json`)).json()).find((p) => p.type === 'page' && p.url.startsWith('http://127')); if (!page) await new Promise((ok) => setTimeout(ok, 100)); }
		const ws = new WebSocket(page.webSocketDebuggerUrl);
		await new Promise((ok) => { ws.onopen = ok; });
		let n = 0;
		const ask = (expression) => new Promise((ok) => {
			const id = ++n;
			ws.addEventListener('message', (m) => { const d = JSON.parse(m.data); if (d.id === id) ok(d); });
			ws.send(JSON.stringify({ id, method: 'Runtime.evaluate', params: { expression, awaitPromise: true, returnByValue: true } }));
		});
		while ((await ask('typeof strip')).result.result.value !== 'function') await new Promise((ok) => setTimeout(ok, 60)); // (the page is not there yet)
		const answer = await ask(`strip(${from}, ${to}, ${every}, ${cols}, ${wide}, ${JSON.stringify(cut)})`);
		const said = answer.result.exceptionDetails;
		if (said) throw new Error(said.exception ? said.exception.description : said.text);
		const r = JSON.parse(answer.result.result.value);
		fs.writeFileSync(out, Buffer.from(r.png.split(',')[1], 'base64'));
		console.log(`${r.n} pictures of a video of ${r.long.toFixed(1)} s, ${r.size.join(' x ')}`);
		end(0);
	} catch (e) { console.log(String(e && e.message)); end(1); }
});
