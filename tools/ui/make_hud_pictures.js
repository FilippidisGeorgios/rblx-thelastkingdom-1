/*
	make_hud_pictures.js - the HUD's pictures as the game shows them (2026-12-25, the developer's own mix of the looks).

	  node tools/ui/make_hud_pictures.js <weapon renders dir> <out dir>

	Takes the steel person and cog (make_simple_icons.js' shapes), the pack (assets/Icons/hud/pic_pack.png) and the three
	weapons (tools/blender/make_icons.py) and lays round each a HAIRLINE of black: about one pixel on the screen, "very,
	very small, only just enough to tell it apart". The pack is made a third lighter. Drawn by Edge without a window, each
	picture on a clear ground. Out: hud_person, hud_gear, hud_pack, hud_sword, hud_spear, hud_bow (.png) and sheet.png (all of
	them on the steel plate at the size of the game, to look at).

	The line's width is in pixels of the PICTURE: LINE = picture size / size on screen.
*/
const fs = require('fs'), path = require('path'), { execFileSync } = require('child_process');
const [renders, outArg] = process.argv.slice(2);
const root = path.resolve(__dirname, '..', '..'), out = path.resolve(outArg);
fs.mkdirSync(out, { recursive: true });
const EDGE = 'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe';
const data = f => 'data:image/png;base64,' + fs.readFileSync(f).toString('base64');

// the person and the cog, in the grey of worn steel
const f = n => n.toFixed(2);
function cog(R, r, n = 8, top = 0.36, foot = 0.56) {
	const p = [], step = 2 * Math.PI / n;
	for (let i = 0; i < n; i++) { const a = i * step - Math.PI / 2; p.push([r, a - step * foot / 2], [R, a - step * top / 2], [R, a + step * top / 2], [r, a + step * foot / 2]); }
	return 'M' + p.map(([q, a]) => f(50 + q * Math.cos(a)) + ' ' + f(50 + q * Math.sin(a))).join('L') + 'Z';
}
const hole = r => `M${50 + r} 50A${r} ${r} 0 1 0 ${50 - r} 50A${r} ${r} 0 1 0 ${50 + r} 50Z`;
const GREY = '<defs><linearGradient id="gr" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#eceae5"/><stop offset="1" stop-color="#adaba6"/></linearGradient></defs>';
const svg = body => `<svg width="256" height="256" viewBox="-6 -6 112 112">${GREY}${body}</svg>`;
const PERSON = svg('<g fill="url(#gr)"><circle cx="50" cy="31" r="20.5"/><path d="M19 94C15.5 94 13 91.5 13 88C13 73 21 61.5 32.5 55.5C36.5 60.5 43 63.5 50 63.5C57 63.5 63.5 60.5 67.500 55.5C79 61.5 87 73 87 88C87 91.5 84.5 94 81 94Z"/></g>');
const GEAR = svg(`<path fill="url(#gr)" stroke="url(#gr)" stroke-width="4" stroke-linejoin="round" fill-rule="evenodd" d="${cog(43, 33)}${hole(17)}"/>`);

const img = (file, size, css) => `<img src="${data(file)}" width="${size}" height="${size}" style="display:block;${css || ''}">`;
const PICTURES = [
	{ name: 'hud_person', size: 256, line: 6.5, html: PERSON },
	{ name: 'hud_gear', size: 256, line: 6.5, html: GEAR },
	{ name: 'hud_pack', size: 512, line: 6, inset: 14, html: img(path.join(root, 'assets/Icons/hud/pic_pack.png'), 484, 'filter:brightness(1.4)') },
	{ name: 'hud_sword', size: 512, line: 5, html: img(path.join(renders, 'icon_sword.png'), 512) },
	{ name: 'hud_spear', size: 512, line: 5, html: img(path.join(renders, 'icon_spear.png'), 512) },
	{ name: 'hud_bow', size: 512, line: 5, html: img(path.join(renders, 'icon_bow.png'), 512) },
];
const page = (w, h, body, bg) => `<!doctype html><meta charset="utf-8"><style>html,body{margin:0;width:${w}px;height:${h}px;overflow:hidden;background:${bg || 'transparent'}}</style>${body}`;
function shoot(name, w, h, html) {
	const file = path.join(out, name + '.html');
	fs.writeFileSync(file, html);
	execFileSync(EDGE, ['--headless=new', '--disable-gpu', '--hide-scrollbars', `--user-data-dir=${path.join(out, 'prof')}`, `--window-size=${w},${h}`, '--default-background-color=00000000', `--screenshot=${path.join(out, name + '.png')}`, 'file:///' + file.replace(/\\/g, '/')], { stdio: 'ignore' });
	fs.unlinkSync(file);
}
for (const p of PICTURES) {
	const filter = `<svg width="0" height="0" style="position:absolute"><filter id="line" x="0" y="0" width="1" height="1" color-interpolation-filters="sRGB"><feMorphology in="SourceAlpha" operator="dilate" radius="${p.line * 0.72}" result="fat"/><feGaussianBlur in="fat" stdDeviation="${p.line * 0.22}" result="soft"/><feComponentTransfer in="soft" result="edge"><feFuncR type="linear" slope="0"/><feFuncG type="linear" slope="0"/><feFuncB type="linear" slope="0"/><feFuncA type="linear" slope="1.25"/></feComponentTransfer><feMerge><feMergeNode in="edge"/><feMergeNode in="SourceGraphic"/></feMerge></filter></svg>`;
	const s = p.size;
	shoot(p.name, s, s, page(s, s, `${filter}<div style="width:${s}px;height:${s}px;box-sizing:border-box;padding:${p.inset || 0}px;filter:url(#line)">${p.html}</div>`));
}
// the sheet: on the steel plate, at the size of the game and three times it
const plate = data(path.join(root, 'assets/Icons/hud/hud_steel.png'));
const cell = (n, box, pic, k, bare) => `<div style="position:relative;display:inline-block;vertical-align:bottom;width:${box * k}px;height:${box * k}px;margin:${8 * k / 2}px;${bare ? '' : `border-image:url(${plate}) 18 fill / ${10 * k}px;`}"><img src="${data(path.join(out, n + '.png'))}" style="position:absolute;left:50%;top:50%;transform:translate(-50%,-50%);width:${pic * k}px"></div>`;
const row = k => cell('hud_person', 48, 32, k) + cell('hud_gear', 48, 33, k) + '<span style="display:inline-block;width:40px"></span>' + cell('hud_pack', 66, 66, k, true) + cell('hud_sword', 62, 58, k) + cell('hud_spear', 62, 58, k) + cell('hud_bow', 62, 58, k);
shoot('sheet', 1300, 380, page(1300, 380, `<div style="padding:10px">${row(3)}<br>${row(1)}</div>`, 'linear-gradient(90deg,#31353f,#5c6069 55%,#23252b)'));
console.log('DONE', out);
