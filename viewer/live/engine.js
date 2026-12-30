// The hunt, played ahead of the picture. The Bend core (core.mjs) does the rules and the thinking; this file
// passes requests around, splits the search over the cores of the pool, and keeps the best moves.
import{DEX,EFFORT,TASTE}from'./config.js';
export const NEVER=4294967295;
const mix=x=>{x=Math.imul(x,2654435761)>>>0;const y=Math.imul((x^(x>>>15))>>>0,2246822519)>>>0,z=Math.imul((y^(y>>>13))>>>0,3266489917)>>>0;return(z^(z>>>16))>>>0};
const nums=s=>s.trim().split(/ +/).map(Number);

export const MAGE=c=>[c&31,c>>5,0,0,0,NEVER,0,NEVER,0,0,6000,800,0,DEX];
export const mob=(kind,prize,x,y)=>[...kind.slice(0,9),prize,x,y,0,0,0,0,NEVER,0,NEVER,0,0,0,kind[5]];

export const read=a=>{const h=a.slice(3,17);let i=23;const fs=[],ms=[];
  for(let n=a[i++];n>0;n--,i+=3)fs.push({x:a[i]&31,y:a[i]>>5,n:a[i+1],until:a[i+2]});
  for(let n=a[i++];n>0;n--,i+=23)ms.push({id:a[i],max:a[i+5],x:a[i+10],y:a[i+11],due:a[i+16],step:a[i+17],awake:a[i+21],hp:a[i+22]});
  return{t:a[0],h:{x:h[0],y:h[1],len:h[4],due:h[5],step:h[6],cast:h[7],tc:h[8],hp:h[10],sp:h[11],cool:h[12],dex:h[13]},mail:a.slice(17,23),fs,ms}};

// What a cast is aimed at: a cell for a Fire Wall, or a Fire Bolt of a level at mob k.
export const aim=tc=>tc>=1024?{k:tc&63,level:(tc-1024)>>6}:{x:tc&31,y:tc>>5};
export const castTime=({tc,dex})=>Math.floor((tc>=1024?aim(tc).level*700:650)*(150-dex)/150);
// How a fight ended: the mage fell; something was killed; or the mage would not engage.
export const verdict=s=>!s.h.hp?'loss':s.ms.some(m=>!m.hp)?'win':'pass';

// scene: {rows, mage: cell, mobs: [numbers]}; net: [base, jitter, percent, spike]; ask(text) -> lines
export class Hunt{
  constructor(scene,net,seed,ask,effort=EFFORT,taste=TASTE){const r=mix(seed);Object.assign(this,{effort,taste:[taste.habit,taste.spare,taste.sp,taste.step,taste.roam].join(' '),rows:scene.rows,net:net.join(' '),seed,ask,frames:[],shots:[],views:[],over:false,stopped:false,now:0,view:0,next:0,busy:0});
    this.state=[0,r%100,(r>>>8)%100,...MAGE(scene.mage),NEVER,0,NEVER,0,NEVER,0,0,scene.mobs.length,...scene.mobs.flat()];this.frames.push(read(this.state))}
  get ready(){return this.over?Infinity:this.frames.length?this.now-1200:0}
  async step(){
    const r=this.rows.join(' ');
    const lines=await this.ask(`1 ${this.now} ${this.view} ${this.next} ${this.now+1000} ${this.seed} ${this.net} ${r} ${this.state.join(' ')}`);
    for(const l of lines){const c=l.indexOf(' '),w=l.slice(0,c),a=nums(l.slice(c));
      if(w==='f')this.frames.push(read(a));
      else if(w==='v')this.views.push(a[1]);
      else{this.view=a[1];this.state=a.slice(2);this.now=a[0]+50;if(w==='choose')await this.choose(a[0],r)}}
    const s=read(this.state);
    if(!s.h.hp||s.ms.every(m=>!m.hp)||this.now>90000||(this.calm>=4&&!s.ms.some(m=>m.hp&&m.awake)))this.over=true}
  async choose(now,r){
    const t0=performance.now(),seed=(mix((this.seed+now*7)>>>0)+5)>>>0,state=this.state.join(' ');
    // While the mage stands, nothing new has happened and no mob has come nearer, the best moves of the last full
    // look are enough for a while. A mob on the fire goes one cell back and forth, that is not nearer.
    const w=read(this.state),mark=[w.h.x,w.h.y,w.h.hp,w.h.sp,...w.ms.map(m=>m.awake+(m.hp?2:0)),...w.fs.map(q=>q.n?1:0)].join();
    const near=Math.min(99,...w.ms.filter(m=>m.hp&&m.awake).map(m=>Math.max(Math.abs(m.x-w.h.x),Math.abs(m.y-w.h.y))));
    const again=this.top&&mark===this.mark&&near>=this.near-1&&now-this.full<this.effort.hold;
    let left=again?this.top.map(c=>({...c,sum:0})):nums((await this.ask(`2 ${r} ${state}`))[0]).map((i,rank)=>({i,rank,sum:0}));
    if(!again){this.full=now;this.mark=mark;this.near=near}
    const rounds=again?this.effort.again:this.effort.first;
    for(let k=0;k<rounds.length;k++){const[n,keep]=rounds[k],parts=[],size=Math.max(1,Math.ceil(Math.min(12,left.length/16)));
      for(let i=0;i<left.length;i+=size)parts.push(left.slice(i,i+size));
      await Promise.all(parts.map(async p=>{const a=nums((await this.ask(`3 ${n} ${now} ${(seed+7919+k*1000)>>>0} ${this.net} ${this.taste} ${p.length} ${p.map(c=>c.i).join(' ')} ${r} ${state}`))[0]);p.forEach((c,i)=>c.sum+=a[i])}));
      if(this.stopped)return;
      left.sort((a,b)=>b.sum-a.sum||a.rank-b.rank);if(!again&&k===0)this.top=left.slice(0,this.effort.top||64);left=left.slice(0,keep)}
    const best=left[0],a=nums((await this.ask(`4 ${best.i} ${now} ${seed} ${this.net} ${r} ${state}`))[0]);
    this.state=a.slice(1);const m=read(this.state).mail;
    const waits=m[0]===NEVER&&m[2]===NEVER;this.next=again&&waits?Math.max(a[0],now+(this.effort.quiet||0)):a[0];
    if(waits)this.calm=(this.calm||0)+1;else{this.calm=0;this.shots.push({now,mail:m})}
    this.busy+=performance.now()-t0}
}
