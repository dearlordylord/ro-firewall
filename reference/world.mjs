import {readFileSync} from 'node:fs';
let src=readFileSync(new URL('astar.mjs',import.meta.url),'utf8');src=src.slice(0,src.indexOf('let total=0')).replace('let h=0,len=0;while(c.p){h=(Math.imul(h,31)+c.d+1)>>>0;c=c.p;len++}return h}','const p=[];while(c.p){p.push(c.d);c=c.p}return p.reverse()}').replace('return 1}','return null}');
const {mix,astar}=await import('data:text/javascript,'+encodeURIComponent(src+'\nexport {mix,astar};'));
const DX=[0,-1,-1,-1,0,1,1,1],DY=[1,1,0,-1,-1,-1,0,1],N=1<<15,sg=Math.sign,NO=-1;
export function fight(R,ms,ch,P,wall,phase,ai){const free=(x,y)=>((R[y]>>>x)&1)===0;let hits=0,t=0;const near=m=>Math.abs(m.x-P[0])<=1&&Math.abs(m.y-P[1])<=1;
 const leave=m=>{if(!m.path.length){m.due=NO;return}m.step=m.path[0]&1?Math.floor(m.speed*14/10):m.speed;m.due=t+m.step};
 const plan=m=>{let g=[P[0]-sg(P[0]-m.x),P[1]-sg(P[1]-m.y)];if(!free(...g)){g=null;for(let i=0;i<8;i++){const q=[P[0]-DX[i],P[1]-DY[i]];if(free(...q)){g=q;break}}}m.path=[];if(g){const p=astar([m.x,m.y],g,R);if(p&&p.length<=20)m.path=p}leave(m)};
 const adv=m=>{m.d=m.path.shift();m.x+=DX[m.d];m.y+=DY[m.d];m.due=NO};const nx=(t,p)=>{const r=(t+100-p)%100;return r?t+100-r:t};
 for(;;){let n=Math.min(nx(t,phase),nx(t,ai));for(const m of ms)if(m.due!==NO)n=Math.min(n,m.due);t=n;if(t>14000)return hits*65536+65535;
  for(const m of ms){if(m.due===t){adv(m);if(near(m))return hits*65536+t;if(m.path.length===1)plan(m);else leave(m)}
   if(t%100===phase&&t>=m.next&&m.x===wall[0]&&m.y>=wall[1]&&m.y<wall[1]+3&&ch[m.y-wall[1]]>0){const i=m.y-wall[1];if(m.due!==NO&&m.due-t<=(m.step>>1))adv(m);ch[i]--;hits++;m.next=t+20;m.due=NO;m.path=[];for(let k=0;k<2&&free(m.x-DX[m.d],m.y-DY[m.d]);k++){m.x-=DX[m.d];m.y-=DY[m.d]}}
   if(t%100===ai&&m.due===NO){if(near(m))return hits*65536+t;plan(m)}}
  t++}}
const run=seed=>{const R=[];for(let y=0;y<32;y++){const q=(seed*64+y)>>>0;R.push(y===0||y===31?0xffffffff:((mix(q)&mix(q+77777>>>0)&mix(q+5555>>>0))|0x80000001)>>>0)}
 const ms=[0,1,2].map(k=>{const r=mix(seed*8+k+3000017>>>0);return{x:8+r%17,y:15+(r>>>8)%5,d:0,path:[],due:NO,step:0,next:0,speed:150+(r>>>16)%6*10}});for(const [x,y] of [[16,10],...ms.map(m=>[m.x,m.y])])R[y]=(R[y]&~(1<<x))>>>0;
 return fight(R,ms,[13,14,15].map(y=>(R[y]>>>17)&1?0:12),[16,10],[17,13],seed%100,seed*7%100)};
let total=0,touch=0,H=0;const t0=performance.now();for(let k=0;k<N;k+=128){let s=0;s=0;for(let i=k;i<k+128;i++){const h=run(i);if((h&65535)!==65535)touch++;H+=h>>>16;s=(Math.imul(s,33)+h)>>>0}total=(total+s)>>>0}
const ms=performance.now()-t0;console.log('ts sum',total,'ms',Math.round(ms),'reached',touch,'avg hits',(H/N).toFixed(1),'of',N,'first',run(0),run(1),run(2));
