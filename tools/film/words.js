/*
words.js - the words of the film as pictures with nothing behind them, one per line, for both shapes of the film.
  node tools/film/words.js <folder for the pictures>
Wide: low in the middle. Upright: high, inside what TikTok leaves free (top 240, sides 120, bottom 660 of 1080 x 1920); "tallTop" in cut.json puts
one lower where a face stands high, "wideLeft" puts one at the left where somebody walks in the middle.
*/
const fs = require('fs'), path = require('path'), { execFileSync } = require('child_process');
const out = path.resolve(process.argv[2]), here = __dirname, repo = path.join(here, '..', '..');
const cut = JSON.parse(fs.readFileSync(path.join(here, 'cut.json'), 'utf8'));
const fontsAt = fs.readdirSync(path.join(process.env.LOCALAPPDATA, 'Roblox/Versions')).map(v => path.join(process.env.LOCALAPPDATA, 'Roblox/Versions', v, 'content/fonts')).find(p => fs.existsSync(path.join(p, 'Fondamento-Regular.ttf')));
const url = p => 'file:///' + p.replace(/\\/g, '/').split('/').map((s, i) => i ? encodeURIComponent(s) : s).join('/');
const chrome = ['C:/Program Files/Google/Chrome/Application/chrome.exe', 'C:/Program Files (x86)/Google/Chrome/Application/chrome.exe'].find(p => fs.existsSync(p));
fs.mkdirSync(out, { recursive: true });
const FORMS = { wide: [2560, 1440], tall: [1080, 1920] };
const css = (form) => `@font-face{font-family:Hand;src:url("${url(path.join(fontsAt, 'Fondamento-Regular.ttf'))}")}
*{margin:0;padding:0;box-sizing:border-box}html,body{width:${FORMS[form][0]}px;height:${FORMS[form][1]}px;overflow:hidden;background:transparent}
.b{position:absolute;left:${form === 'wide' ? 200 : 100}px;right:${form === 'wide' ? 200 : 100}px;text-align:center;font-family:Hand;color:#efe6d2;line-height:1.16;letter-spacing:.012em;
text-shadow:0 0 5px rgba(0,0,0,.95),0 3px 16px rgba(0,0,0,.92),0 0 52px rgba(0,0,0,.75),0 0 110px rgba(0,0,0,.55)}
.off{visibility:hidden}.low{bottom:${form === 'wide' ? 128 : 0}px}.high{top:300px}.mid{top:50%;transform:translateY(-50%)}
.say{font-size:${form === 'wide' ? 104 : 98}px}.threat{font-size:${form === 'wide' ? 124 : 112}px}
.steel{position:absolute;left:50%;transform:translateX(-50%)}`;
function shoot(name, form, body) {
	const h = path.join(out, `${name}_${form}.html`), p = path.join(out, `${name}_${form}.png`);
	fs.writeFileSync(h, `<!doctype html><meta charset="utf-8"><style>${css(form)}</style><body>${body}`);
	execFileSync(chrome, ['--headless=new', '--disable-gpu', '--hide-scrollbars', '--allow-file-access-from-files', '--force-device-scale-factor=1', '--default-background-color=00000000', `--window-size=${FORMS[form].join(',')}`, `--screenshot=${p}`, url(h)], { stdio: 'ignore' });
	fs.unlinkSync(h); console.log(name, form, fs.statSync(p).size);
}
for (const form of Object.keys(FORMS)) {
	const groups = []; cut.words.forEach((w, i) => { if (w.row) groups[groups.length - 1].push(i); else groups.push([i]); });
	for (const g of groups) for (const i of g) {
		const w0 = cut.words[g[0]], where = w0.middle ? 'mid' : form === 'wide' ? 'low' : 'high';
		const rows = g.map(k => { const w = cut.words[k], t = (form === 'tall' && w.tall || (form === 'wide' ? w.wide || w.text.replace(/\n/g, ' ') : w.text)); return `<div class="${k === i ? '' : 'off'}">${t.split('\n').join('<br>')}</div>`; }).join('');
		shoot('word' + i, form, `<div class="b ${where} ${w0.threat ? 'threat' : 'say'}"${form === 'tall' && w0.tallTop ? ` style="top:${w0.tallTop}px"` : form === 'wide' && w0.wideLeft ? ` style="left:${w0.wideLeft}px;text-align:left"` : ''}>${rows}</div>`);
	}
	const T = url(path.join(repo, 'assets/UI/loading/source/title.png')), wide = form === 'wide';
	const steel = `<img class="steel" src="${T}" style="width:${wide ? 1380 : 940}px;top:${wide ? 180 : 330}px;filter:drop-shadow(0 10px 40px rgba(0,0,0,.8))">`;
	shoot('steel', form, steel);
	shoot('play', form, `<div class="b" style="top:${wide ? 728 : 1010}px;font-size:${wide ? 112 : 96}px">Play it on Roblox</div>`);
	shoot('friends', form, `<div class="b" style="top:${wide ? 868 : 1140}px;font-size:${wide ? 76 : 68}px;color:#cfc3aa">Alone, or with friends</div>`);
}
