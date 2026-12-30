// node film.js <out.html> <spec> [step] [cols] [width] [root]
// spec: rows with ";": "sword_fell" (out of the guard), "sword_fell>sword_back@0.6" (the second begins 0.6 s into the first), "body:sword_fell" is not drawn
// Every row: small pictures one after another as the player sees them (80 degrees high, 16:9), the shield in its corner, the way of the point behind it.
const fs=require('fs'); const root=(process.argv[7]||process.cwd()).replace(/\\/g,'/'); const { open } = require(process.cwd().replace(/\\/g,'/') + '/tools/luau/place.js');
const out=process.argv[2], spec=(process.argv[3]||'sword_fell;sword_back;sword_crown;sword_thrust').split(';'), STEP=+(process.argv[4]||1/30), COLS=+(process.argv[5]||18), W=+(process.argv[6]||150);
const place=open('world',{side:'client',print(){},root}); place.patience=1e9;
const rows=spec.map(s=>{const m=/^(\w+)(?:>(\w+)@([\d.]+))?(?:\+([\d.]+))?$/.exec(s.trim()); return {a:m[1],b:m[2]||'',at:+(m[3]||0),from:+(m[4]||0)}});
const text=place.luau(`local rows, step, cols = ...
local M = require(game:GetService("ReplicatedStorage").Shared.Anim.SwordMoves)
local out = {}
for _, want in rows do
	local guard, hand = M.hand(), M.hand()
	M.guard(true, 0, {}, guard) M.guard(true, 0, {}, hand)
	local run, name = M.begin(M.EYE[want.a], hand), want.a
	if want.b ~= "" then
		M.sample(run, want.at - 1/60, guard, hand)
		local p, d = hand.p, hand.d
		M.sample(run, want.at, guard, hand)
		M.pace(hand, p, d, 1/60)
		run, name = M.begin(M.EYE[want.b], hand), want.b
	end
	local move = M.EYE[name]
	local row = { name = (if want.b ~= "" then want.a .. " > " else "") .. name, hit = move.hit, length = move.length, f = {}, way = {}, from = want.from }
	for i = 0, cols - 1 do
		local t = want.from + i * step
		M.sample(run, math.min(t, move.length), guard, hand)
		local f = M.frame(hand.p, hand.d, hand.x)
		table.insert(row.f, { f.Position.X, f.Position.Y, f.Position.Z, f.XVector.X, f.XVector.Y, f.XVector.Z, f.YVector.X, f.YVector.Y, f.YVector.Z, f.ZVector.X, f.ZVector.Y, f.ZVector.Z })
	end
	for t = 0, move.length, 1/120 do
		M.sample(run, t, guard, hand)
		local p = hand.p + hand.d * 4.7
		table.insert(row.way, { p.X, p.Y, p.Z, t })
	end
	table.insert(out, row)
end
return game:GetService("HttpService"):JSONEncode(out)`, place.toLua(rows), STEP, COLS)[0];
const list=JSON.parse(typeof text==='string'?text:require(process.cwd().replace(/\\/g,'/')+'/tools/luau/runtime.js').toText(text));
const H=Math.round(W*9/16), T=Math.tan(40*Math.PI/180), BACK=0.5; // (the moves are written from the point the camera turns about: half a stud before it)
const pr=(p)=>{const z=-(p[2]-BACK); if(z<0.05) return null; return [W/2+p[0]/z/T*H/2, H/2-p[1]/z/T*H/2, z]};
const add=(a,b,k)=>[a[0]+b[0]*k,a[1]+b[1]*k,a[2]+b[2]*k];
function clip(poly){const near=BACK-0.12,o=[];for(let i=0;i<poly.length;i++){const a=poly[i],b=poly[(i+1)%poly.length],ina=a[2]<near,inb=b[2]<near;if(ina)o.push(a);if(ina!==inb){const k=(near-a[2])/(b[2]-a[2]);o.push(add(a,[b[0]-a[0],b[1]-a[1],b[2]-a[2]],k))}}return o}
const poly=(pts,fill,stroke,w=0.5)=>{const c=clip(pts).map(pr);if(c.length<3||c.some(p=>!p))return '';return `<polygon points="${c.map(p=>p[0].toFixed(1)+','+p[1].toFixed(1)).join(' ')}" fill="${fill}" stroke="${stroke}" stroke-width="${w}"/>`};
let svg='';
list.forEach((row,r)=>{ for(let i=0;i<COLS;i++){const m=row.f[i]; if(!m) continue; const p=[m[0],m[1],m[2]],x=[m[3],m[4],m[5]],y=[m[6],m[7],m[8]],z=[m[9],m[10],m[11]], t=row.from+i*STEP;
  // boxes: along y from..to, half sizes across x and z; sides sorted by depth
  const box=(a,b,hx,hz,cols)=>{const c=(s,u,v)=>add(add(add(p,y,s),x,u*hx),z,v*hz);const f=[[[c(a,1,1),c(b,1,1),c(b,1,-1),c(a,1,-1)],cols[0]],[[c(a,-1,1),c(b,-1,1),c(b,-1,-1),c(a,-1,-1)],cols[1]],[[c(a,1,1),c(b,1,1),c(b,-1,1),c(a,-1,1)],cols[2]],[[c(a,1,-1),c(b,1,-1),c(b,-1,-1),c(a,-1,-1)],cols[2]],[[c(b,1,1),c(b,1,-1),c(b,-1,-1),c(b,-1,1)],cols[3]],[[c(a,1,1),c(a,1,-1),c(a,-1,-1),c(a,-1,1)],cols[3]]];
    const mid=q=>q.reduce((s,v)=>add(s,v,0.25),[0,0,0]);return f.map(q=>{const m=mid(q[0]);return {d:m[0]*m[0]+m[1]*m[1]+(m[2]-BACK)**2,s:poly(q[0],q[1],'#0005',0.3)}})};
  let parts=[...box(0.95,3.2,0.17,0.05,['#e8503a','#7d8fae','#aebfd6','#ccd']),...box(3.2,4.3,0.15,0.04,['#e8503a','#7d8fae','#b9c9df','#ccd']),...box(4.3,4.7,0.07,0.03,['#e8503a','#7d8fae','#c9d7ea','#dde']),...box(0.78,0.98,0.6,0.1,['#e0b24a','#a67d25','#c79a3a','#e8c56a']),...box(-0.6,0.78,0.09,0.09,['#ddd','#bbb','#e8e8ee','#fff']),...box(-0.78,-0.6,0.14,0.14,['#e0b24a','#a67d25','#c79a3a','#e8c56a'])];
  parts=parts.filter(q=>q.s).sort((a,b)=>b.d-a.d);
  const way=row.way.filter(q=>q[3]<=t+0.001&&q[3]>t-0.1).map(q=>pr([q[0],q[1],q[2]])).filter(Boolean);
  let g=way.length>1?`<polyline points="${way.map(q=>q[0].toFixed(1)+','+q[1].toFixed(1)).join(' ')}" fill="none" stroke="#ffb040" stroke-width="1" opacity="0.7"/>`:'';
  // the shield: its corner of the picture
  const sx=(px)=>px/1920*W, sy=(py)=>py/1079*H; const sh=`<polygon points="${[[0,1079],[0,878],[200,868],[440,790],[690,868],[741,880],[741,1079]].map(q=>sx(q[0]).toFixed(1)+','+sy(q[1]).toFixed(1)).join(' ')}" fill="#241c18" stroke="#6b5a4a" stroke-width="0.8"/>`;
  const far=-(p[2]-BACK)>2.2; const body=parts.map(q=>q.s).join('');
  const near=Math.abs(t-row.hit)<STEP/2+1e-6;
  svg+=`<svg x="${i*(W+3)}" y="${r*(H+14)+11}" width="${W}" height="${H}" viewBox="0 0 ${W} ${H}"><rect width="${W}" height="${H}" fill="#10151f"/><rect y="${H*0.52}" width="${W}" height="${H*0.48}" fill="#1b2330"/>${far?g+body+sh:sh+g+body}<circle cx="${W/2}" cy="${H/2}" r="1.2" fill="#fff"/>${near?`<rect width="${W}" height="${H}" fill="none" stroke="#ff6040" stroke-width="2"/>`:''}</svg>`;
  svg+=`<text x="${i*(W+3)+2}" y="${r*(H+14)+9}" font-size="9" fill="${near?'#ff6040':'#bbb'}" font-family="Arial">${i===0?row.name+'  ':''}${t.toFixed(3)}</text>`;
}});
const w=COLS*(W+3),h=list.length*(H+14);
fs.writeFileSync(out,`<!doctype html><body style="margin:0;background:#000"><svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}">${svg}</svg></body>`);
console.log(w,h);
