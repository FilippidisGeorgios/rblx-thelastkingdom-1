#!/usr/bin/env node
/*
	paper.js - the papers of the game, drawn as pages and photographed by the Chrome that is on the machine (docs/systems/Papers.md).

	  node tools/ui/paper.js [name ...]      writes assets/UI/paper/<name>.png

	  papyrus     the sheet every letter lies on: cream, its reeds faint, its edges a little torn; transparent round it
	  map         the map of the Catacombs: rooms as a hand remembered them, no way drawn, nobody on it
	  map_words   "MAP" and an arrow under it, in chalk, transparent (it stands on the pier over the map)
	  quiet       "STAY QUIET" in chalk, transparent

	Black ink on cream paper (the developer's word, 2026-12-27). Nothing is taken from outside: filters and strokes.
*/
const fs = require("fs"), path = require("path"), cp = require("child_process"), os = require("os");
const OUT = path.join(__dirname, "..", "..", "assets", "UI", "paper");
const CHROME = ["C:/Program Files/Google/Chrome/Application/chrome.exe", "C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe"].find((p) => fs.existsSync(p));
let s = 7; const rnd = (a = 0, b = 1) => ((s = (s * 48271) % 2147483647), a + ((b - a) * s) / 2147483647);

// a torn outline: points along the four sides, each a little in or out, now and then a bite
function torn(w, h, m, step, deep) {
	const p = [], j = () => (rnd() < 0.08 ? rnd(deep * 1.2, deep * 2.6) : rnd(0, deep));
	for (let x = m; x < w - m; x += rnd(step * 0.5, step * 1.5)) p.push([x, m + j()]);
	for (let y = m; y < h - m; y += rnd(step * 0.5, step * 1.5)) p.push([w - m - j(), y]);
	for (let x = w - m; x > m; x -= rnd(step * 0.5, step * 1.5)) p.push([x, h - m - j()]);
	for (let y = h - m; y > m; y -= rnd(step * 0.5, step * 1.5)) p.push([m + j(), y]);
	return "M" + p.map((q) => q.map((n) => n.toFixed(1)).join(",")).join("L") + "Z";
}
function sheet(w, h, seed) {
	s = seed;
	const d = torn(w, h, 14, 13, 5);
	return `
<defs>
 <filter id="reed" x="0" y="0" width="100%" height="100%" color-interpolation-filters="sRGB">
  <feTurbulence type="fractalNoise" baseFrequency="0.004 0.32" numOctaves="3" seed="${seed}" result="a"/>
  <feTurbulence type="fractalNoise" baseFrequency="0.30 0.005" numOctaves="3" seed="${seed + 3}" result="b"/>
  <feTurbulence type="fractalNoise" baseFrequency="0.006 0.008" numOctaves="4" seed="${seed + 9}" result="c"/>
  <feColorMatrix in="a" type="matrix" values="0 0 0 0 .55  0 0 0 0 .42  0 0 0 0 .24  .7 0 0 0 -.30" result="a1"/>
  <feColorMatrix in="b" type="matrix" values="0 0 0 0 .55  0 0 0 0 .42  0 0 0 0 .24  .62 0 0 0 -.28" result="b1"/>
  <feColorMatrix in="c" type="matrix" values="0 0 0 0 .66  0 0 0 0 .51  0 0 0 0 .29  .85 0 0 0 -.40" result="c1"/>
  <feMerge><feMergeNode in="c1"/><feMergeNode in="a1"/><feMergeNode in="b1"/></feMerge>
 </filter>
 <filter id="soft"><feGaussianBlur stdDeviation="16"/></filter>
 <filter id="wob" x="-5%" y="-5%" width="110%" height="110%"><feTurbulence type="fractalNoise" baseFrequency=".035" numOctaves="2" seed="4" result="n"/><feDisplacementMap in="SourceGraphic" in2="n" scale="5" xChannelSelector="R" yChannelSelector="G"/></filter>
 <clipPath id="cut"><path d="${d}"/></clipPath>
</defs>
<path d="${d}" fill="#f4ead0"/>
<g clip-path="url(#cut)">
 <rect width="${w}" height="${h}" filter="url(#reed)"/>
 <path d="${d}" fill="none" stroke="#a5793f" stroke-width="34" opacity=".34" filter="url(#soft)"/>
 <path d="${d}" fill="none" stroke="#7d5526" stroke-width="3" opacity=".55"/>
</g>`;
}
const svg = (w, h, body) => `<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}">${body}</svg>`;

// chalk: the stroke broken by the grain of the stone
const chalk = `<defs><filter id="chalk" x="-5%" y="-5%" width="110%" height="110%"><feTurbulence type="fractalNoise" baseFrequency=".5" numOctaves="3" seed="2" result="g"/><feTurbulence type="fractalNoise" baseFrequency=".03" numOctaves="2" seed="8" result="w"/><feDisplacementMap in="SourceGraphic" in2="w" scale="7" result="d"/><feColorMatrix in="g" type="matrix" values="0 0 0 0 1 0 0 0 0 1 0 0 0 0 1 -3.4 0 0 0 2.35" result="m"/><feComposite in="d" in2="m" operator="in"/></filter></defs>`;

const pages = {
	papyrus: () => [1024, 1280, svg(1024, 1280, sheet(1024, 1280, 11))],
	map_words: () => [512, 384, svg(512, 384, chalk + `<g filter="url(#chalk)" fill="#efe8d6" stroke="#efe8d6"><text x="256" y="205" font-family="Gabriola" font-weight="700" font-size="250" text-anchor="middle" stroke-width="5">MAP</text><path d="M256 232 C250 268 262 300 256 344 M226 312 L256 350 L288 310" fill="none" stroke-width="13" stroke-linecap="round" stroke-linejoin="round"/></g>`)],
	quiet: () => [768, 256, svg(768, 256, chalk + `<g filter="url(#chalk)" fill="#e6dfcc" stroke="#e6dfcc"><text x="384" y="176" font-family="Gabriola" font-weight="700" font-size="168" text-anchor="middle" stroke-width="3" letter-spacing="6">STAY QUIET</text></g>`)],
	map: () => {
		const W = 1280, H = 960;
		let b = sheet(W, H, 23);
		s = 99;
		// a room as a hand draws it: a loop that does not quite close, gone over twice
		const room = (cx, cy, rx, ry, sq = 0.75) => {
			let o = "";
			for (let k = 0; k < 2; k++) {
				const p = [], off = rnd(0, 6.28);
				for (let i = 0; i <= 26; i++) { const a = off + (i / 26) * 6.5, c = Math.cos(a), t = Math.sin(a), m = Math.pow(Math.pow(Math.abs(c), 2 / sq) + Math.pow(Math.abs(t), 2 / sq), -sq / 2); p.push([cx + c * m * (rx + rnd(-5, 5)), cy + t * m * (ry + rnd(-5, 5))]); }
				o += `<path d="M${p.map((q) => q.map((n) => n.toFixed(1)).join(" ")).join("L")}" fill="none" stroke-width="${k ? 2.5 : 5}" opacity="${k ? 0.55 : 1}"/>`;
			}
			return o;
		};
		const text = (x, y, t, size = 66, a = "middle") => `<text x="${x}" y="${y}" font-family="Gabriola" font-weight="700" font-size="${size}" text-anchor="${a}" stroke="none">${t}</text>`;
		// a way leaves a room and is lost: nobody remembers how it went on
		const lost = (x, y, dx, dy) => { let o = "", px = x, py = y; for (let i = 0; i < 4; i++) { const l = 20 - i * 3, nx = px + dx * l + rnd(-5, 5), ny = py + dy * l + rnd(-5, 5); o += `<path d="M${px} ${py}L${nx} ${ny}" stroke-width="${4 - i * 0.7}" opacity="${0.8 - i * 0.18}"/>`; px = nx + dx * 12; py = ny + dy * 12; } return o; };
		const lever = (x, y) => `<g stroke-width="6"><path d="M${x - 17} ${y + 20}L${x + 17} ${y + 20}L${x + 12} ${y + 4}L${x - 12} ${y + 4}Z" fill="#1a1512"/><path d="M${x} ${y + 4}L${x + 20} ${y - 30}"/><circle cx="${x + 21}" cy="${y - 33}" r="7" fill="#1a1512"/></g>`;
		const spiral = (x, y, r) => { const p = []; for (let i = 0; i < 60; i++) { const a = i * 0.32, q = (r * i) / 60; p.push((x + Math.cos(a) * q).toFixed(1) + " " + (y + Math.sin(a) * q * 0.8).toFixed(1)); } return `<path d="M${p.join("L")}" fill="none" stroke-width="4"/>`; };
		const skull = (x, y) => `<path d="M${x - 22} ${y - 4}C${x - 26} ${y - 40} ${x + 26} ${y - 40} ${x + 22} ${y - 4}C${x + 22} ${y + 6} ${x + 12} ${y + 8} ${x + 12} ${y + 18}L${x - 12} ${y + 18}C${x - 12} ${y + 8} ${x - 22} ${y + 6} ${x - 22} ${y - 4}Z" fill="none" stroke-width="4.5"/><circle cx="${x - 9}" cy="${y - 6}" r="5.5" fill="#1a1512"/><circle cx="${x + 9}" cy="${y - 6}" r="5.5" fill="#1a1512"/><path d="M${x - 4} ${y + 18}v-8M${x + 4} ${y + 18}v-8" stroke-width="3"/>`;
		const gate = (x, y) => `<path d="M${x - 34} ${y + 30}V${y - 12}C${x - 30} ${y - 46} ${x + 30} ${y - 46} ${x + 34} ${y - 12}V${y + 30}M${x - 17} ${y + 30}V${y - 32}M${x} ${y + 30}V${y - 38}M${x + 17} ${y + 30}V${y - 32}M${x - 34} ${y}H${x + 34}" fill="none" stroke-width="5"/>`;
		const bars = (x, y) => `<path d="M${x - 30} ${y - 26}V${y + 26}M${x - 15} ${y - 26}V${y + 26}M${x} ${y - 26}V${y + 26}M${x + 15} ${y - 26}V${y + 26}M${x + 30} ${y - 26}V${y + 26}M${x - 36} ${y - 26}H${x + 36}M${x - 36} ${y + 26}H${x + 36}" fill="none" stroke-width="5"/>`;
		b += `<g filter="url(#wob)" stroke="#1a1512" fill="#1a1512" stroke-linecap="round" stroke-linejoin="round">`;
		b += spiral(1120, 300, 62) + text(1120, 420, "Way down") + lost(1040, 300, -1, 0);
		b += room(850, 330, 118, 150) + `<rect x="826" y="262" width="46" height="46" fill="none" stroke-width="6"/>` + text(850, 385, "The hall", 76) + lost(740, 230, -0.7, -0.6) + lost(725, 340, -1, 0.05) + lost(880, 500, 0.15, 1);
		b += room(490, 180, 122, 76) + skull(430, 172) + lever(540, 168) + text(490, 318, "The bones") + lost(370, 210, -1, 0.3);
		b += room(480, 510, 132, 86) + `<path d="M404 500q34 -34 68 0q-34 34 -68 0M400 526L480 470" fill="none" stroke-width="6"/>` + lever(540, 505) + text(480, 660, "His room") + lost(345, 530, -1, 0.2) + lost(560, 610, 0.6, 0.7);
		b += room(900, 720, 132, 84) + bars(850, 716) + lever(950, 712) + text(900, 866, "The cells") + lost(765, 740, -1, 0.1);
		b += room(215, 610, 92, 78) + gate(215, 610) + text(215, 752, "The gate") + lost(210, 775, -0.2, 1);
		b += spiral(140, 850, 46) + text(196, 872, "Way out", 66, "start");
		b += text(640, 104, "", 80);
		b += `</g>`;
		return [W, H, svg(W, H, b)];
	},
};
const want = process.argv.slice(2);
fs.mkdirSync(OUT, { recursive: true });
for (const name of want.length ? want : Object.keys(pages)) {
	const [w, h, body] = pages[name]();
	const html = path.join(os.tmpdir(), "tlk_" + name + ".html");
	fs.writeFileSync(html, `<!doctype html><meta charset="utf-8"><style>html,body{margin:0;background:transparent;overflow:hidden}svg{display:block}</style>${body}`);
	const out = path.join(OUT, name + ".png");
	cp.execFileSync(CHROME, ["--headless=new", "--disable-gpu", "--hide-scrollbars", "--default-background-color=00000000", `--window-size=${w},${h}`, "--force-device-scale-factor=1", `--screenshot=${out}`, "file:///" + html.replace(/\\/g, "/")], { stdio: "ignore" });
	console.log(name, w + "x" + h, fs.statSync(out).size);
}
