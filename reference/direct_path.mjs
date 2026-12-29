import {readFileSync} from 'node:fs';
let src=readFileSync(new URL('astar.mjs',import.meta.url),'utf8');src=src.slice(0,src.indexOf('let total=0'));
const {mix,cell,astar}=await import('data:text/javascript,'+encodeURIComponent(src+'\nexport {mix,cell,astar};'));
const D=new Map([['0,1',0],['-1,1',1],['-1,0',2],['-1,-1',3],['0,-1',4],['1,-1',5],['1,0',6],['1,1',7]]);
for(const [name,f] of [['25%',(q)=>mix(q)&mix(q+77777>>>0)],['12%',(q)=>mix(q)&mix(q+77777>>>0)&mix(q+5555>>>0)],['3%',q=>mix(q)&mix(q+77777>>>0)&mix(q+5555>>>0)&mix(q+333>>>0)&mix(q+99>>>0)]]){
 let clear=0,bad=0,n=0,ex=null;for(let seed=0;seed<60000;seed++){const R=[];for(let y=0;y<32;y++)R.push(y===0||y===31?0xffffffff:(f((seed*64+y)>>>0)|0x80000001)>>>0);
  const a=cell(mix(seed+1000003>>>0)),b0=cell(mix(seed+2000003>>>0));const b=[Math.min(30,Math.max(1,a[0]+(b0[0]%29)-14)),Math.min(30,Math.max(1,a[1]+(b0[1]%29)-14))];for(const c of [a,b])R[c[1]]=(R[c[1]]&~(1<<c[0]))>>>0;if(a[0]===b[0]&&a[1]===b[1])continue;n++;
  const free=(x,y)=>((R[y]>>>x)&1)===0;let [x,y]=a,ok=true;const ds=[];while(ok&&(x!==b[0]||y!==b[1])){const dx=Math.sign(b[0]-x),dy=Math.sign(b[1]-y);if(!free(x+dx,y+dy)||dx&&dy&&(!free(x+dx,y)||!free(x,y+dy)))ok=false;ds.push(D.get(dx+','+dy));x+=dx;y+=dy}
  if(!ok)continue;clear++;let h=0;for(const d of ds.reverse())h=(Math.imul(h,31)+d+1)>>>0;if(h!==astar(a,b,R)){bad++;ex??=[a,b]}}
 console.log(name,'pairs',n,'direct clear',(100*clear/n).toFixed(0)+'%','A* differs',bad,ex?JSON.stringify(ex):'');}
