// node tools/ui/make_flag.js <out.html>   The flag of Asterfall (configs/Opening): bordeaux wool, the gold star of nine points
// (the one on the lobby's guards and on the chapel's wall), a swallow's tail. 1024 x 512, the staff on the left.
const fs = require('fs');
const star = (cx, cy, R, r, n) => { let p = []; for (let i = 0; i < n * 2; i++) { const a = -Math.PI / 2 + i * Math.PI / n, q = i % 2 ? r : R; p.push((cx + Math.cos(a) * q).toFixed(1) + ',' + (cy + Math.sin(a) * q).toFixed(1)); } return p.join(' '); };
const html = `<!doctype html><style>html,body{margin:0;background:transparent}</style>
<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="512" viewBox="0 0 1024 512">
<defs>
<clipPath id="c"><path d="M0 6 L1016 6 L846 256 L1016 506 L0 506 Z"/></clipPath>
<filter id="w" x="0" y="0" width="1" height="1"><feTurbulence type="fractalNoise" baseFrequency="0.9 0.35" numOctaves="2" seed="4"/><feColorMatrix values="0 0 0 0 0  0 0 0 0 0  0 0 0 0 0  0.9 0 0 0 -0.28"/></filter>
<filter id="d" x="0" y="0" width="1" height="1"><feTurbulence type="fractalNoise" baseFrequency="0.008 0.012" numOctaves="4" seed="9"/><feColorMatrix values="0 0 0 0 0  0 0 0 0 0  0 0 0 0 0  1.4 0 0 0 -0.52"/></filter>
<linearGradient id="g" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#e6bb62"/><stop offset=".55" stop-color="#c4923e"/><stop offset="1" stop-color="#93682a"/></linearGradient>
</defs>
<g clip-path="url(#c)">
<rect width="1024" height="512" fill="#6e1a24"/>
<path d="M0 6 L1016 6 L846 256 L1016 506 L0 506 Z" fill="none" stroke="#bd8d3e" stroke-width="44"/>
<path d="M0 6 L1016 6 L846 256 L1016 506 L0 506 Z" fill="none" stroke="#4e1019" stroke-width="22"/>
<polygon points="${star(400, 256, 176, 82, 9)}" fill="url(#g)" stroke="#5c3d16" stroke-width="5"/>
<circle cx="400" cy="256" r="46" fill="#6e1a24" stroke="#5c3d16" stroke-width="5"/>
<circle cx="400" cy="256" r="24" fill="url(#g)"/>
<rect width="1024" height="512" filter="url(#w)" opacity=".5"/>
<rect width="1024" height="512" filter="url(#d)" opacity=".55"/>
<rect width="26" height="512" fill="#3c2c22"/>
</g></svg>`;
fs.writeFileSync(process.argv[2], html);
