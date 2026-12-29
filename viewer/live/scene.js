// A situation: a 32x32 piece of a real map, the mage in the middle, mobs drawn by the map's own spawn numbers.
import{MAPS,KINDS}from'./data.js';
import{mob}from'./engine.js';
const CROWD=[[1,48],[2,26],[3,13],[4,8],[6,5]];
const pick=pairs=>{let r=Math.random()*pairs.reduce((s,p)=>s+p[1],0);for(const[v,w]of pairs)if((r-=w)<0)return v;return pairs[0][0]};
const free=new Map();
const cells=m=>{if(!free.has(m.name))free.set(m.name,Uint8Array.from(atob(m.free),c=>c.charCodeAt(0)));const b=free.get(m.name);return(x,y)=>x>=0&&y>=0&&x<m.w&&y<m.h&&(b[(y*m.w+x)>>3]>>((y*m.w+x)&7)&1)};
export const open=(rows,x,y)=>x>0&&y>0&&x<31&&y<31&&!((rows[y]>>>x)&1);
// the cells the mage can walk to
export const room=(rows,c)=>{const seen=new Set([c]),todo=[c];while(todo.length){const q=todo.pop(),x=q&31,y=q>>5;for(const[a,b]of[[1,0],[-1,0],[0,1],[0,-1]]){const n=(y+b)*32+x+a;if(open(rows,x+a,y+b)&&!seen.has(n)){seen.add(n);todo.push(n)}}}return seen};
// only: take no other kind of mob.
export const place=(map,count,only)=>{const m=MAPS.find(q=>q.name===map)||MAPS[Math.floor(Math.random()*MAPS.length)],at=cells(m);
  for(;;){const ox=Math.floor(Math.random()*(m.w-32)),oy=Math.floor(Math.random()*(m.h-32)),rows=[];let n=0;
    for(let y=0;y<32;y++){let r=0;for(let x=0;x<32;x++){const ok=x>0&&y>0&&x<31&&y<31&&at(ox+x,oy+y);if(ok)n++;else r=(r|(1<<x))>>>0}rows.push(r)}
    if(n<380||n>720)continue;
    let mage=0,best=99;for(let y=1;y<31;y++)for(let x=1;x<31;x++){const d=Math.abs(x-15)+Math.abs(y-15);if(d<best&&open(rows,x,y)){best=d;mage=y*32+x}}
    const far=[...room(rows,mage)].filter(c=>Math.max(Math.abs((c&31)-(mage&31)),Math.abs((c>>5)-(mage>>5)))>=8);
    if(far.length<120)continue;
    const mobs=[];for(let k=count||pick(CROWD);k>0;k--){const[c]=far.splice(Math.floor(Math.random()*far.length),1);mobs.push({id:only||+pick(Object.entries(m.spawns)),x:c&31,y:c>>5})}
    return{map:m.name,rows,mage,mobs}}};
export const numbers=async(s,net,ask,prizes)=>({rows:s.rows,mage:s.mage,mobs:await Promise.all(s.mobs.map(async q=>{const k=KINDS[q.id].k,key=q.id+':'+net;
  if(!prizes.has(key))prizes.set(key,ask(`0 ${net.join(' ')} ${k.slice(0,9).join(' ')}`).then(l=>+l[0]));return mob(k,await prizes.get(key),q.x,q.y)}))});
