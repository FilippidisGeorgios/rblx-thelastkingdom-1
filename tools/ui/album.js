#!/usr/bin/env node
/*
	album.js - the album of old pictures, drawn as pages and photographed by the Chrome on the machine (docs/systems/Album.md).

	  node tools/ui/album.js [name ...]                 writes assets/UI/album/<name>.png
	      open       the open book: a leather cover, two cream pages, the shadow of the spine; transparent round it
	      empty      the place of a picture that is not found: four corner mounts and a faint square, transparent
	      corners    only the four corner mounts, to lie over a picture, transparent
	      glow       a soft round light, white, transparent (tinted by the game)
	      drawing    what the child gave the King: charcoal on a torn piece, the King with his crown, and he smiles

	  node tools/ui/album.js print <capture.jpg> <name> [cx] [cy] [zoom]
	      a picture of the story out of a capture of its stage: cut to 4:3 round (cx, cy) (shares of the capture, .5 .5),
	      brown like an old print, its light uneven, scratched and stained, on its own cream card with a worn edge:
	      assets/UI/album/pictures/<name>.png

	Nothing is taken from outside: filters and strokes, and captures of our own stages.
*/
const fs = require("fs"), path = require("path"), cp = require("child_process"), os = require("os");
const OUT = path.join(__dirname, "..", "..", "assets", "UI", "album");
const CHROME = ["C:/Program Files/Google/Chrome/Application/chrome.exe", "C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe"].find((p) => fs.existsSync(p));
let s = 7; const rnd = (a = 0, b = 1) => ((s = (s * 48271) % 2147483647), a + ((b - a) * s) / 2147483647);
const svg = (w, h, body) => `<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}">${body}</svg>`;

// a page's edge: straight as far as a hand can cut, worn in places
function worn(x0, y0, x1, y1, deep, step) {
	const p = [], j = () => (rnd() < 0.05 ? rnd(deep, deep * 2.2) : rnd(0, deep));
	for (let x = x0; x < x1; x += rnd(step * 0.6, step * 1.5)) p.push([x, y0 + j()]);
	for (let y = y0; y < y1; y += rnd(step * 0.6, step * 1.5)) p.push([x1 - j(), y]);
	for (let x = x1; x > x0; x -= rnd(step * 0.6, step * 1.5)) p.push([x, y1 - j()]);
	for (let y = y1; y > y0; y -= rnd(step * 0.6, step * 1.5)) p.push([x0 + j(), y]);
	return "M" + p.map((q) => q.map((n) => n.toFixed(1)).join(",")).join("L") + "Z";
}
const paperFilter = (id, seed) => `<filter id="${id}" x="0" y="0" width="100%" height="100%" color-interpolation-filters="sRGB">
  <feTurbulence type="fractalNoise" baseFrequency="0.004 0.32" numOctaves="3" seed="${seed}" result="a"/>
  <feTurbulence type="fractalNoise" baseFrequency="0.30 0.005" numOctaves="3" seed="${seed + 3}" result="b"/>
  <feTurbulence type="fractalNoise" baseFrequency="0.006 0.008" numOctaves="4" seed="${seed + 9}" result="c"/>
  <feColorMatrix in="a" type="matrix" values="0 0 0 0 .55 0 0 0 0 .42 0 0 0 0 .24 .5 0 0 0 -.22" result="a1"/>
  <feColorMatrix in="b" type="matrix" values="0 0 0 0 .55 0 0 0 0 .42 0 0 0 0 .24 .45 0 0 0 -.21" result="b1"/>
  <feColorMatrix in="c" type="matrix" values="0 0 0 0 .66 0 0 0 0 .51 0 0 0 0 .29 .8 0 0 0 -.38" result="c1"/>
  <feMerge><feMergeNode in="c1"/><feMergeNode in="a1"/><feMergeNode in="b1"/></feMerge></filter>`;

function mount(x, y, r, w = 60) {
	// a corner mount: a little pocket of dark paper, a lit edge
	return `<g transform="translate(${x} ${y}) rotate(${r})"><path d="M0 0H${w}L0 ${w}Z" fill="#17110c"/><path d="M${w} 0L0 ${w}" stroke="#4a3a2a" stroke-width="2.4"/><path d="M${w - 13} 4L4 ${w - 13}" stroke="#2f241a" stroke-width="1.6"/></g>`;
}
const four = (x0, y0, x1, y1, w) => mount(x0, y0, 0, w) + mount(x1, y0, 90, w) + mount(x1, y1, 180, w) + mount(x0, y1, 270, w);

const pages = {
	open: () => {
		const W = 1600, H = 1024;
		s = 31;
		const L = worn(66, 52, 806, 966, 3.4, 16), R = worn(794, 52, 1534, 966, 3.4, 16);
		const iron = (x, y, r) => `<g transform="translate(${x} ${y}) rotate(${r})"><path d="M0 14Q0 0 14 0H118Q122 30 84 42Q50 50 42 84Q30 122 0 118Z" fill="url(#iron)" stroke="#0d0c0b" stroke-width="3"/><circle cx="24" cy="24" r="8" fill="#6a665f" stroke="#141210" stroke-width="3"/><circle cx="96" cy="16" r="5" fill="#5a564f" stroke="#141210" stroke-width="2"/><circle cx="16" cy="96" r="5" fill="#5a564f" stroke="#141210" stroke-width="2"/></g>`;
		return [W, H, svg(W, H, `<defs>${paperFilter("p1", 11)}${paperFilter("p2", 41)}
<filter id="leather" x="0" y="0" width="100%" height="100%" color-interpolation-filters="sRGB"><feTurbulence type="fractalNoise" baseFrequency=".09" numOctaves="4" seed="5" result="n"/><feDiffuseLighting in="n" surfaceScale="2.4" lighting-color="#7a4a2c" result="l"><feDistantLight azimuth="235" elevation="52"/></feDiffuseLighting><feTurbulence type="fractalNoise" baseFrequency=".006" numOctaves="3" seed="9" result="b"/><feColorMatrix in="b" type="matrix" values="0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 1.5 0 0 0 -.5" result="d"/><feMerge><feMergeNode in="l"/><feMergeNode in="d"/></feMerge></filter>
<filter id="soft"><feGaussianBlur stdDeviation="14"/></filter><filter id="drop" x="-10%" y="-10%" width="120%" height="125%"><feGaussianBlur stdDeviation="10"/></filter>
<linearGradient id="iron" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#5c5852"/><stop offset=".5" stop-color="#35322e"/><stop offset="1" stop-color="#1d1b19"/></linearGradient>
<linearGradient id="spineL" x1="1" y1="0" x2="0" y2="0"><stop offset="0" stop-color="#2a1a0c" stop-opacity=".78"/><stop offset=".05" stop-color="#4a3118" stop-opacity=".42"/><stop offset=".16" stop-color="#6a4a26" stop-opacity=".16"/><stop offset=".34" stop-color="#6a4a26" stop-opacity="0"/></linearGradient>
<linearGradient id="spineR" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#2a1a0c" stop-opacity=".78"/><stop offset=".05" stop-color="#4a3118" stop-opacity=".42"/><stop offset=".16" stop-color="#6a4a26" stop-opacity=".16"/><stop offset=".34" stop-color="#6a4a26" stop-opacity="0"/></linearGradient>
<clipPath id="cover"><rect x="22" y="18" width="1556" height="984" rx="26"/></clipPath><clipPath id="cl"><path d="${L}"/></clipPath><clipPath id="cr"><path d="${R}"/></clipPath></defs>
<rect x="24" y="26" width="1552" height="984" rx="28" fill="#000" opacity=".55" filter="url(#drop)"/>
<g clip-path="url(#cover)"><rect width="${W}" height="${H}" fill="#3a2214"/><rect width="${W}" height="${H}" filter="url(#leather)" opacity=".75"/><rect x="22" y="18" width="1556" height="984" rx="26" fill="none" stroke="#120a05" stroke-width="16" opacity=".6"/><rect x="40" y="36" width="1520" height="948" rx="14" fill="none" stroke="#a9793e" stroke-width="2.5" stroke-dasharray="9 7" opacity=".55"/></g>
${iron(20, 16, 0)}${iron(1580, 16, 90)}${iron(1580, 1004, 180)}${iron(20, 1004, 270)}
${[5, 4, 3, 2, 1].map((k) => `<rect x="${66 - k * 2}" y="${52 + k * 3}" width="${1468 + k * 4}" height="914" rx="3" fill="${k % 2 ? "#cdb98f" : "#e3d2ab"}" stroke="#8a6b3c" stroke-width=".8"/>`).join("")}
<path d="${L}" fill="#f3e8cd"/><path d="${R}" fill="#f3e8cd"/>
<g clip-path="url(#cl)"><rect x="60" y="40" width="760" height="940" filter="url(#p1)"/><path d="${L}" fill="none" stroke="#a5793f" stroke-width="30" opacity=".3" filter="url(#soft)"/><rect x="60" y="40" width="746" height="940" fill="url(#spineL)"/></g>
<g clip-path="url(#cr)"><rect x="790" y="40" width="760" height="940" filter="url(#p2)"/><path d="${R}" fill="none" stroke="#a5793f" stroke-width="30" opacity=".3" filter="url(#soft)"/><rect x="794" y="40" width="746" height="940" fill="url(#spineR)"/></g>
<path d="M800 52V966" stroke="#1c1008" stroke-width="3" opacity=".8"/>
<path d="M812 40C818 300 806 640 822 1008L838 996L852 1012C838 660 846 300 838 40Z" fill="#5a0d1c"/><path d="M816 40C822 300 810 640 826 1004" stroke="#8b2036" stroke-width="3" fill="none" opacity=".7"/>`)];
	},
	empty: () => [800, 600, svg(800, 600, `<rect x="16" y="16" width="768" height="568" fill="#7a5c34" opacity=".10"/><rect x="16" y="16" width="768" height="568" fill="none" stroke="#7a5c34" stroke-width="3" stroke-dasharray="4 10" opacity=".45"/>${four(8, 8, 792, 592, 74)}`)],
	// a child of eight draws: everything in one line, heads too big, the crown biggest of all. The sad king of the story smiles here.
	drawing: () => {
		const W = 640, H = 800;
		s = 77;
		const edge = worn(14, 12, W - 12, H - 14, 9, 26);
		const j = (n) => n + rnd(-3.2, 3.2);
		// a stroke is drawn twice, never quite on the same line
		const line = (pts, w = 7, o = 0.9) => [0, 1].map((k) => `<path d="M${pts.map((p) => `${j(p[0]).toFixed(1)} ${j(p[1]).toFixed(1)}`).join("L")}" stroke="#2b2320" stroke-width="${w * (k ? 0.55 : 1)}" opacity="${k ? o * 0.55 : o}"/>`).join("");
		const ring = (cx, cy, rx, ry, w = 7, from = -0.3) => line(Array.from({ length: 23 }, (_, i) => { const a = from + (i / 21) * Math.PI * 2; return [cx + rx * Math.cos(a) * (1 + 0.03 * Math.sin(a * 3)), cy + ry * Math.sin(a)]; }), w);
		const gold = (d) => `<path d="${d}" fill="#b98a2e" opacity=".62"/><path d="${d}" stroke="#7d5a1a" stroke-width="3" opacity=".6"/>`;
		const king = gold("M188 212L176 96L222 152L262 74L300 150L348 90L342 212Z") + line([[188, 212], [176, 96], [222, 152], [262, 74], [300, 150], [348, 90], [342, 212], [186, 214]], 7)
			+ ring(265, 290, 86, 84) + line([[234, 270], [235, 284]], 11) + line([[298, 268], [299, 282]], 11)
			+ line([[222, 316], [240, 338], [266, 346], [292, 338], [312, 312]], 8) // he smiles
			+ line([[196, 338], [214, 392], [262, 420], [312, 394], [336, 338]], 6, 0.75) + line([[232, 370], [240, 398]], 4, 0.6) + line([[264, 376], [264, 408]], 4, 0.6) + line([[296, 372], [288, 400]], 4, 0.6)
			+ line([[208, 408], [150, 668], [384, 670], [322, 406]], 8) + line([[190, 500], [128, 560]], 8) + line([[340, 470], [418, 540]], 8)
			+ line([[222, 670], [220, 716], [196, 720]], 8) + line([[310, 670], [312, 716], [338, 720]], 8);
		const child = ring(486, 508, 44, 43, 6) + line([[470, 500], [471, 508]], 8) + line([[500, 499], [501, 507]], 8) + line([[466, 522], [486, 536], [506, 521]], 6)
			+ line([[454, 484], [462, 456], [476, 470], [488, 448], [500, 468], [514, 456], [520, 486]], 5)
			+ line([[472, 552], [444, 668], [532, 668], [502, 551]], 6) + line([[462, 590], [418, 540]], 6) + line([[512, 590], [552, 624]], 6) + line([[470, 668], [470, 712]], 6) + line([[508, 668], [510, 712]], 6);
		const sun = ring(536, 132, 40, 38, 6) + Array.from({ length: 9 }, (_, i) => { const a = (i / 9) * 6.283; return line([[536 + 56 * Math.cos(a), 132 + 54 * Math.sin(a)], [536 + 82 * Math.cos(a), 132 + 80 * Math.sin(a)]], 5, 0.7); }).join("");
		const ground = line([[60, 724], [180, 716], [330, 726], [470, 716], [590, 722]], 5, 0.65);
		return [W, H, svg(W, H, `<defs>${paperFilter("p", 23)}<filter id="coal" x="-5%" y="-5%" width="110%" height="110%"><feTurbulence type="fractalNoise" baseFrequency=".75" numOctaves="2" seed="4" result="n"/><feDisplacementMap in="SourceGraphic" in2="n" scale="4.5" result="d"/><feColorMatrix in="n" type="matrix" values="0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 -2.6 2.15" result="m"/><feComposite in="d" in2="m" operator="in"/></filter>
<filter id="soft"><feGaussianBlur stdDeviation="16"/></filter><clipPath id="c"><path d="${edge}"/></clipPath></defs>
<path d="${edge}" fill="#ead9b4"/><g clip-path="url(#c)"><rect width="${W}" height="${H}" filter="url(#p)"/><path d="${edge}" fill="none" stroke="#7a5326" stroke-width="40" opacity=".42" filter="url(#soft)"/>
<path d="M0 402Q320 396 640 408" stroke="#8a6b3c" stroke-width="3" opacity=".55" fill="none"/><path d="M0 405Q320 399 640 411" stroke="#fff6de" stroke-width="2" opacity=".6" fill="none"/>
<path d="M322 0Q316 400 326 800" stroke="#8a6b3c" stroke-width="3" opacity=".45" fill="none"/><g filter="url(#coal)" fill="none" stroke-linecap="round" stroke-linejoin="round">${king}${child}${sun}${ground}</g></g>`)];
	},
	corners: () => [800, 600, svg(800, 600, four(4, 4, 796, 596, 78))],
	glow: () => [256, 256, svg(256, 256, `<defs><radialGradient id="g"><stop offset="0" stop-color="#fff" stop-opacity="1"/><stop offset=".25" stop-color="#fff" stop-opacity=".55"/><stop offset=".6" stop-color="#fff" stop-opacity=".14"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></radialGradient></defs><circle cx="128" cy="128" r="128" fill="url(#g)"/>`)],
};

function shoot(name, w, h, html, out) {
	const file = path.join(os.tmpdir(), "tlk_album_" + name + ".html");
	fs.writeFileSync(file, `<!doctype html><meta charset="utf-8"><style>html,body{margin:0;background:transparent;overflow:hidden}svg,canvas{display:block}</style>${html}`);
	fs.mkdirSync(path.dirname(out), { recursive: true });
	cp.execFileSync(CHROME, ["--headless=new", "--disable-gpu", "--hide-scrollbars", "--default-background-color=00000000", "--allow-file-access-from-files", "--virtual-time-budget=4000", `--window-size=${w},${h}`, "--force-device-scale-factor=1", `--screenshot=${out}`, "file:///" + file.replace(/\\/g, "/")], { stdio: "ignore" });
	console.log(name, w + "x" + h, fs.statSync(out).size);
}

function print(file, name, cx = 0.5, cy = 0.5, zoom = 1) {
	const [iw, ih] = cp.execFileSync("ffprobe", ["-v", "error", "-select_streams", "v:0", "-show_entries", "stream=width,height", "-of", "csv=p=0", file]).toString().trim().split(",").map(Number);
	const W = 1024, H = 768, M = 34;
	s = 1 + [...name].reduce((a, c) => a * 31 + c.charCodeAt(0), 7) % 100000;
	const seed = Math.floor(rnd(1, 90));
	const ch = ih / zoom, cw = (ch * 4) / 3, k = (H - 2 * M) / ch; // the capture's piece that is seen, and how much it is scaled
	const x = Math.min(iw - cw, Math.max(0, iw * cx - cw / 2)), y = Math.min(ih - ch, Math.max(0, ih * cy - ch / 2));
	const card = worn(5, 5, W - 5, H - 5, 3.2, 15), inside = worn(M, M, W - M, H - M, 1.4, 22);
	const data = "data:image/" + (file.endsWith("png") ? "png" : "jpeg") + ";base64," + fs.readFileSync(file).toString("base64");
	let scratches = "";
	for (let i = 0; i < 12; i++) { const a = rnd(M, W - M), b = rnd(M, H - M), l = rnd(20, 170); scratches += `<path d="M${a} ${b}q${rnd(-7, 7)} ${l / 2} ${rnd(-9, 9)} ${l}" stroke="#f7ead0" stroke-width="${rnd(0.5, 1.5)}" fill="none" opacity="${rnd(0.15, 0.5)}"/>`; }
	for (let i = 0; i < 46; i++) scratches += `<circle cx="${rnd(M, W - M)}" cy="${rnd(M, H - M)}" r="${rnd(0.5, 2)}" fill="${rnd() < 0.7 ? "#f7ead0" : "#3a2410"}" opacity="${rnd(0.2, 0.65)}"/>`;
	const crease = rnd() < 0.6 ? `<path d="M${rnd(W * 0.72, W * 0.9)} 5L${W - 5} ${rnd(H * 0.16, H * 0.34)}" stroke="#fff3da" stroke-width="2.4" opacity=".55"/>` : `<path d="M5 ${rnd(H * 0.66, H * 0.84)}L${rnd(W * 0.14, W * 0.3)} ${H - 5}" stroke="#fff3da" stroke-width="2.4" opacity=".55"/>`;
	const body = svg(W, H, `<defs>${paperFilter("card", seed)}
<filter id="old" x="0" y="0" width="100%" height="100%" color-interpolation-filters="sRGB"><feGaussianBlur stdDeviation=".55"/><feColorMatrix type="matrix" values=".33 .52 .15 0 0 .33 .52 .15 0 0 .33 .52 .15 0 0 0 0 0 1 0"/><feComponentTransfer><feFuncR type="table" tableValues=".13 .30 .50 .70 .86 .97"/><feFuncG type="table" tableValues=".085 .205 .375 .565 .755 .90"/><feFuncB type="table" tableValues=".055 .125 .245 .40 .585 .745"/></feComponentTransfer></filter>
<filter id="grain" x="0" y="0" width="100%" height="100%"><feTurbulence type="fractalNoise" baseFrequency=".85" numOctaves="2" seed="${seed}"/><feColorMatrix type="matrix" values="0 0 0 0 .2 0 0 0 0 .13 0 0 0 0 .07 .9 0 0 0 -.42"/></filter>
<filter id="stain" x="0" y="0" width="100%" height="100%"><feTurbulence type="fractalNoise" baseFrequency=".0045 .006" numOctaves="4" seed="${seed + 5}"/><feColorMatrix type="matrix" values="0 0 0 0 .93 0 0 0 0 .80 0 0 0 0 .56 1.7 0 0 0 -.92"/></filter>
<radialGradient id="v" cx=".5" cy=".48" r=".74"><stop offset=".5" stop-color="#1c0f05" stop-opacity="0"/><stop offset="1" stop-color="#1c0f05" stop-opacity=".78"/></radialGradient>
<filter id="soft"><feGaussianBlur stdDeviation="9"/></filter><clipPath id="c"><path d="${card}"/></clipPath><clipPath id="i"><path d="${inside}"/></clipPath></defs>
<path d="${card}" fill="#efe2c2"/><g clip-path="url(#c)"><rect width="${W}" height="${H}" filter="url(#card)"/><path d="${card}" fill="none" stroke="#8f6a37" stroke-width="16" opacity=".4" filter="url(#soft)"/></g>
<g clip-path="url(#i)"><g filter="url(#old)"><image href="${data}" x="${M - x * k}" y="${M - y * k}" width="${iw * k}" height="${ih * k}" preserveAspectRatio="none"/></g>
<rect width="${W}" height="${H}" filter="url(#stain)" opacity=".42"/><rect width="${W}" height="${H}" fill="url(#v)"/><rect width="${W}" height="${H}" filter="url(#grain)" opacity=".5"/>${scratches}</g>
<path d="${inside}" fill="none" stroke="#4a3118" stroke-width="1.6" opacity=".7"/><g clip-path="url(#c)">${crease}</g>`);
	shoot("print_" + name, W, H, body, path.join(OUT, "pictures", name + ".png"));
}

const want = process.argv.slice(2);
if (want[0] === "print") print(want[1], want[2], Number(want[3] || 0.5), Number(want[4] || 0.5), Number(want[5] || 1));
else for (const name of want.length ? want : Object.keys(pages)) { const [w, h, b] = pages[name](); shoot(name, w, h, b, path.join(OUT, name + ".png")); }
