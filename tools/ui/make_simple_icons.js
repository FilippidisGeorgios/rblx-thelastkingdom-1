// The simple icons of the three looks, as SVG -> one HTML page per icon set, cropped later.
const fs=require('fs'),path=require('path');
const out=process.argv[2];
const f=n=>n.toFixed(2);
// --- gear: 8 blunt teeth, softly rounded
function gear(R,r,hole,n=8,top=0.36,foot=0.56){
  const p=[];const step=2*Math.PI/n;
  for(let i=0;i<n;i++){const a=i*step-Math.PI/2;
    p.push([r,a-step*foot/2],[R,a-step*top/2],[R,a+step*top/2],[r,a+step*foot/2]);}
  return p.map(([q,a])=>[50+q*Math.cos(a),50+q*Math.sin(a)]);
}
const poly=pts=>'M'+pts.map(p=>f(p[0])+' '+f(p[1])).join('L')+'Z';
const G=poly(gear(43,33,14));
const hole=r=>`M${50+r} 50A${r} ${r} 0 1 0 ${50-r} 50A${r} ${r} 0 1 0 ${50+r} 50Z`;
// --- person
const HEAD=(r,y)=>`<circle cx="50" cy="${y}" r="${r}"/>`;
// weapons are drawn upright and laid on the diagonal
const lay=(s,a=45,k=1,dx=0,dy=0)=>`<g transform="translate(${50+dx} ${50+dy}) rotate(${a}) scale(${k}) translate(-50 -50)">${s}</g>`;
const W={
 blade:'M50 -15L57 -3L57 66L43 66L43 -3Z', guard:'<rect x="28" y="65" width="44" height="8" rx="3.5"/>',
 grip:'<rect x="45.5" y="73" width="9" height="25" rx="2"/>', pommel:'<circle cx="50" cy="103" r="7"/>',
 haft:'<rect x="46" y="-8" width="8" height="122" rx="3.5"/>',
 axe:'M56 -1C66 -3 76 -9 84 -16C95 4 95 34 80 52C74 42 66 35 56 32Z',
 axepoll:'<rect x="40" y="2" width="8" height="24" rx="2"/>',
 shaft:'<rect x="46.8" y="20" width="6.4" height="98" rx="3"/>',
 leaf:'M50 -20C61 -6 62 8 54.5 24L45.5 24C38 8 39 -6 50 -20Z', collar:'<rect x="44.5" y="23" width="11" height="9" rx="2.5"/>',
 mhaft:'<rect x="46" y="28" width="8" height="86" rx="3.5"/>',
 mace:'<path d="M45 -14H55V34H45Z"/><path d="M57 -8L69 0C73 6 73 14 69 20L57 28Z"/><path d="M43 -8L31 0C27 6 27 14 31 20L43 28Z"/>',
 stave:'M30 -14C40 -10 78 14 78 50C78 86 40 110 30 114', string:'M31 -12L31 112',
};
const bowDefs=(c1,c2,c3,sw=9)=>`<path d="${W.string}" stroke="${c3}" stroke-width="3"/><path d="${W.stave}" fill="none" stroke="${c1}" stroke-width="${sw}" stroke-linecap="round"/><path d="M76 37V63" stroke="${c2}" stroke-width="${sw+4.5}" stroke-linecap="round"/>`;

// ---------- FLAT: one colour, whole shapes
const w='#fff';
const flat={
 person:`<g fill="${w}">${HEAD(20,29)}<path d="M50 56C70 56 86 70 86 89C86 92.500 84 94 81 94H19C16 94 14 92.500 14 89C14 70 30 56 50 56Z"/></g>`,
 gear:`<path fill="${w}" stroke="${w}" stroke-width="5" stroke-linejoin="round" fill-rule="evenodd" d="${G}${hole(16.5)}"/>`,
 sword:lay(`<g fill="${w}"><path d="${W.blade}"/>${W.guard}${W.grip}${W.pommel}</g>`,45,.93),
 axe:lay(`<g fill="${w}">${W.haft}<path d="${W.axe}"/>${W.axepoll}</g>`,30,.84,-11,2),
 spear:lay(`<g fill="${w}">${W.shaft}<path d="${W.leaf}"/>${W.collar}</g>`,45,.93),
 mace:lay(`<g fill="${w}">${W.mhaft}${W.mace}</g>`,45,.9),
 bow:lay(bowDefs(w,w,w),-135,.78,5,5),
};
// ---------- STEEL: the same shapes in their own quiet colours, one soft shade across
const defs=`<defs><linearGradient id="st" x1="0" x2="1"><stop offset="0" stop-color="#f1f2f4"/><stop offset=".5" stop-color="#d3d6db"/><stop offset=".5" stop-color="#a3a8b0"/><stop offset="1" stop-color="#8b9099"/></linearGradient>
<linearGradient id="gr" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#e6e4df"/><stop offset="1" stop-color="#a9a7a2"/></linearGradient>
<linearGradient id="wd" x1="0" x2="1"><stop offset="0" stop-color="#a5784a"/><stop offset="1" stop-color="#6d4a2a"/></linearGradient></defs>`;
const st='url(#st)',wd='url(#wd)',ir='#6b6f77',le='#5a3b24';
const steel={
 // the shoulders are bitten where the head sits: the "bitten ring"
 person:`${defs}<g fill="url(#gr)">${HEAD(20.5,31)}<path d="M19 94C15.500 94 13 91.500 13 88C13 73 21 61.500 32.500 55.500C36.500 60.500 43 63.500 50 63.500C57 63.500 63.500 60.500 67.500 55.500C79 61.500 87 73 87 88C87 91.500 84.500 94 81 94Z"/></g>`,
 gear:`${defs}<path fill="url(#gr)" stroke="url(#gr)" stroke-width="4" stroke-linejoin="round" fill-rule="evenodd" d="${G}${hole(17)}"/><circle cx="50" cy="50" r="24.500" fill="none" stroke="#000" stroke-opacity=".16" stroke-width="2"/>`,
 sword:defs+lay(`<path d="${W.blade}" fill="${st}"/><g fill="${ir}">${W.guard}${W.pommel}</g><g fill="${le}">${W.grip}</g>`,45,.93),
 axe:defs+lay(`<g fill="${wd}">${W.haft}</g><path d="${W.axe}" fill="${st}"/><g fill="${ir}">${W.axepoll}</g>`,30,.84,-11,2),
 spear:defs+lay(`<g fill="${wd}">${W.shaft}</g><path d="${W.leaf}" fill="${st}"/><g fill="${ir}">${W.collar}</g>`,45,.93),
 mace:defs+lay(`<g fill="${wd}">${W.mhaft}</g><g fill="${st}">${W.mace}</g>`,45,.9),
 bow:defs+lay(bowDefs('#a5784a','#5a3b24','#e4ddcb'),-135,.78,5,5),
};
// ---------- LINE: a clean outline, nothing filled
const L=(s,sw=6.5)=>`<g fill="none" stroke="${w}" stroke-width="${sw}" stroke-linejoin="round" stroke-linecap="round">${s}</g>`;
const line={
 person:L(`<circle cx="50" cy="31" r="18"/><path d="M15 90C15 72 30 61 50 61C70 61 85 72 85 90"/>`,7.5),
 gear:L(`<path d="${poly(gear(42,32.5,0,8,.38,.6))}"/><circle cx="50" cy="50" r="13"/>`,7),
 sword:L(lay(`<path d="${W.blade}"/><path d="M29 69H71"/><path d="M50 71V104"/>`,45,.9)),
 axe:L(lay(`<path d="M50 -8V112"/><path d="M52 0C64 -2 76 -9 84 -16C95 4 95 34 80 52C74 42 66 35 52 32"/>`,30,.82,-11,2)),
 spear:L(lay(`<path d="M50 26V116"/><path d="${W.leaf}"/>`,45,.92)),
 mace:L(lay(`<path d="M50 36V112"/><path d="M50 -14V34"/><path d="M50 -10L66 0C70 6 70 14 66 20L50 32L34 20C30 14 30 6 34 0Z"/>`,45,.9)),
 bow:L(lay(`<path d="${W.stave}"/><path d="${W.string}" stroke-width="3.4"/><path d="M66 40H86M66 60H86" stroke-width="5"/>`,-135,.78,5,5)),
};
const S=256,names=['person','gear','sword','axe','spear','mace','bow'];
for(const [set,o] of Object.entries({flat,steel,line})){
  const svgs=names.map((n,i)=>`<svg style="position:absolute;left:${i*S}px;top:0" width="${S}" height="${S}" viewBox="-4 -4 108 108">${o[n].replace(/url\(#(\w+)\)/g,`url(#$1${i})`).replace(/id="(\w+)"/g,`id="$1${i}"`)}</svg>`).join('');
  fs.writeFileSync(path.join(out,set+'.html'),`<!doctype html><style>html,body{margin:0;background:transparent}</style>${svgs}`);
}
// ---------- the plates (9-sliced): realistic dark grey, a fine grain, no rivets
const plate=(top,bot,hi,edge,grain,rad)=>`<svg style="position:absolute;left:0;top:0" width="128" height="128" viewBox="0 0 128 128"><defs><linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${top}"/><stop offset="1" stop-color="${bot}"/></linearGradient>
<filter id="n" x="0" y="0" width="1" height="1"><feTurbulence type="fractalNoise" baseFrequency=".55 .8" numOctaves="3" seed="7"/><feColorMatrix values="0 0 0 0 .5  0 0 0 0 .5  0 0 0 0 .5  .9 0 0 0 -.28"/></filter>
<clipPath id="c"><rect x="1" y="1" width="126" height="126" rx="${rad}"/></clipPath></defs>
<rect x="1" y="1" width="126" height="126" rx="${rad}" fill="url(#g)"/><g clip-path="url(#c)" opacity="${grain}" style="mix-blend-mode:overlay"><rect width="128" height="128" filter="url(#n)"/></g>
<rect x="2.500" y="2.500" width="123" height="123" rx="${rad-1.5}" fill="none" stroke="${edge}" stroke-width="3"/><path d="M${rad+3} 5.500H${125-rad}" stroke="${hi}" stroke-width="2" stroke-linecap="round" opacity=".75"/></svg>`;
fs.writeFileSync(path.join(out,'plate_steel.html'),`<!doctype html><style>html,body{margin:0;background:transparent}</style>${plate('#55575b','#55575b','#9a9da3','#1b1c1e',.6,14)}`);
