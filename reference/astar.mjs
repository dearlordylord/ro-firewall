const N=1<<17;const mix=x=>{x=Math.imul(x,2654435761)>>>0;let y=Math.imul((x^(x>>>15))>>>0,2246822519)>>>0;let z=Math.imul((y^(y>>>13))>>>0,3266489917)>>>0;return (z^(z>>>16))>>>0;};
const DX=[0,-1,-1,-1,0,1,1,1],DY=[1,1,0,-1,-1,-1,0,1];
const cell=r=>[1+r%30,1+(r>>>8)%30];
function astar(s,t,R){const free=(x,y)=>((R[y]>>>x)&1)===0;const heap=[],nodes=new Array(1024);
 const sw=(a,b)=>{const q=heap[a];heap[a]=heap[b];heap[b]=q};
 const down=(i)=>{while(i>0){const p=(i-1)>>1;if(heap[p].f<=heap[i].f)break;sw(p,i);i=p}};
 const up=i0=>{let i=i0,l=2*i+1;while(l<heap.length){const r=l+1;const c=(r>=heap.length||heap[l].f<heap[r].f)?l:r;sw(i,c);i=c;l=2*i+1}while(i>i0){const p=(i-1)>>1;if(heap[p].f<=heap[i].f)break;sw(p,i);i=p}};
 const add=(x,y,g,d,par)=>{const f=g+10*(Math.abs(t[0]-x)+Math.abs(t[1]-y)),k=y*32+x,n=nodes[k];if(n){if(g<n.g){n.g=g;n.d=d;n.p=par;n.f=f;if(!n.o){heap.push(n);down(heap.length-1)}else{const i=heap.indexOf(n);down(i);up(i)}n.o=true}return}const m={x,y,g,d,p:par,f,o:true};nodes[k]=m;heap.push(m);down(heap.length-1)};
 add(s[0],s[1],0,0,null);let c;while(heap.length){c=heap[0];const last=heap.pop();if(heap.length){heap[0]=last;up(0)}c.o=false;const {x,y}=c;if(x===t[0]&&y===t[1]){let h=0,len=0;while(c.p){h=(Math.imul(h,31)+c.d+1)>>>0;c=c.p;len++}return h}
 const n=free(x,y+1),S=free(x,y-1),e=free(x+1,y),w=free(x-1,y);
 for(const [q,a,b,g,d] of [[S&&e,1,-1,14,5],[e,1,0,10,6],[n&&e,1,1,14,7],[n,0,1,10,0],[n&&w,-1,1,14,1],[w,-1,0,10,2],[S&&w,-1,-1,14,3],[S,0,-1,10,4]])if(q&&free(x+a,y+b))add(x+a,y+b,c.g+g,d,c)}return 1}
let total=0,none=0;const t0=performance.now();for(let k=0;k<N;k+=512){let sum=0;for(let seed=k;seed<k+512;seed++){const R=[];for(let y=0;y<32;y++){const q=(seed*64+y)>>>0;R.push(y===0||y===31?0xffffffff:((mix(q)&mix((q+77777)>>>0))|0x80000001)>>>0)}const a=cell(mix((seed+1000003)>>>0)),b=cell(mix((seed+2000003)>>>0));for(const c of [a,b])R[c[1]]=(R[c[1]]&~(1<<c[0]))>>>0;const h=astar(a,b,R);if(h===1)none++;sum=(Math.imul(sum,33)+h)>>>0}total=(total+sum)>>>0}
console.log('ts sum',total,'searches',N,'no path',none,'ms',Math.round(performance.now()-t0));
