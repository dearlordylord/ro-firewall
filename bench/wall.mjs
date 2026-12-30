#!/usr/bin/env node
// Play the wall's fights number FIRST .. FIRST+COUNT-1 and add them up: how fights end, and what the mage casts.
// usage: wall.mjs FIRST COUNT [DIR of the page, default viewer/live]
import{Worker,isMainThread,parentPort,workerData}from'node:worker_threads';
import{resolve}from'node:path';
import{pathToFileURL}from'node:url';
const[first,count,dir]=isMainThread?[+process.argv[2],+process.argv[3],resolve(process.argv[4]||new URL('../viewer/live',import.meta.url).pathname)]:workerData;
const get=f=>import(pathToFileURL(dir+'/'+f));
if(!isMainThread){
  let out=[];const core=await(await get('core.mjs')).default({print:x=>out.push(x),printErr:x=>console.error(x)});core._core_open();
  const ask=async q=>{out=[];core.ccall('core_call',null,['string'],[q]);return out},prizes=new Map();
  const{Hunt,read,NEVER}=await get('engine.js'),{fight}=await get('scene.js'),{NET}=await get('config.js');
  parentPort.on('message',async seed=>{const h=new Hunt(await fight(seed,ask,prizes),NET,seed,ask);while(!h.over)await h.step();
    const f=h.frames,e=read(h.state),r={seed,dead:+!e.h.hp,mobs:e.ms.length,kills:e.ms.filter(m=>!m.hp).length,lost:6000-e.h.hp,sp:800-e.h.sp,fw:0,idle:0,bolts:0,broken:0,time:0,hits:0,steps:0,span:0};
    const walls=new Map(),box=[99,99,0,0];
    for(let i=1;i<f.length;i++){const a=f[i-1],b=f[i];if(b.ms.some((m,k)=>!m.hp&&a.ms[k].hp))r.time=b.t;
      if(a.h.cast<NEVER&&b.h.cast===NEVER){if(b.h.sp===a.h.sp)r.broken++;else if(a.h.tc>=1024)r.bolts++;else r.fw++}
      if(b.ms.some(m=>m.hp&&m.awake)){const{x,y}=b.h;box[0]=Math.min(box[0],x);box[1]=Math.min(box[1],y);box[2]=Math.max(box[2],x);box[3]=Math.max(box[3],y);if(x!==a.h.x||y!==a.h.y)r.steps++}
      for(const q of b.fs){const w=walls.get(q.until)||{hits:0,end:q.until};walls.set(q.until,w);const o=a.fs.find(p=>p.until===q.until&&p.x===q.x&&p.y===q.y);if(o&&q.n<o.n)w.hits+=o.n-q.n}}
    r.hits=[...walls.values()].reduce((s,w)=>s+w.hits,0);r.span=box[2]<box[0]?0:Math.max(box[2]-box[0],box[3]-box[1]);
    r.idle=[...walls.values()].filter(w=>!w.hits).length;parentPort.postMessage(r)});parentPort.postMessage(null)}
else{const all=[];let next=first;
  await Promise.all(Array.from({length:Math.min(8,count)},()=>new Promise(done=>{const w=new Worker(new URL(import.meta.url),{workerData:[first,count,dir]});
    w.on('message',r=>{if(r)all.push(r);if(next<first+count)w.postMessage(next++);else{w.terminate();done()}})})));
  const s=k=>all.reduce((a,r)=>a+r[k],0),kills=s('kills'),won=all.filter(r=>r.kills);
  console.log(`${dir.split('/').slice(-2).join('/')}: ${count} fights, deaths ${s('dead')}, killed ${kills} of ${s('mobs')}, health lost per fight ${Math.round(s('lost')/count)}`);
  console.log(`  per kill: ${(s('fw')/kills).toFixed(2)} FW, ${(s('bolts')/kills).toFixed(2)} bolts, ${Math.round(s('sp')/kills)} SP; FW that hit nobody ${s('idle')} of ${s('fw')}; casts lost ${s('broken')}`);
  console.log(`  last kill at ${(won.reduce((a,r)=>a+r.time,0)/won.length/1000).toFixed(1)} s, per mob ${(s('time')/kills/1000).toFixed(1)} s`);
  const met=all.filter(r=>r.fw);
  console.log(`  hits per FW ${(s('hits')/s('fw')).toFixed(1)}; in fights: cells walked per kill ${(s('steps')/kills).toFixed(1)}, the mage's fight spans ${(met.reduce((a,r)=>a+r.span,0)/met.length).toFixed(1)} cells, over 12 in ${met.filter(r=>r.span>12).length} of ${met.length}`);
  if(process.env.LIST)for(const r of all.sort((a,b)=>a.seed-b.seed))console.log(JSON.stringify(r))}
