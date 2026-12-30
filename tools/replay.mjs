#!/usr/bin/env node
// Play a fight of the wall again from its code and print it move by move. usage: replay.mjs CODE [CODE ...]
// If the code names another build, find it with: git log --format=%h -- viewer/live, and check it out.
import{Worker,isMainThread,parentPort}from'node:worker_threads';
import{readFileSync}from'node:fs';
import{createHash}from'node:crypto';
import{availableParallelism}from'node:os';
const at=f=>new URL('../viewer/live/'+f,import.meta.url);
if(!isMainThread){let out=[];const core=await(await import(at('core.mjs'))).default({print:x=>out.push(x),printErr:x=>out.push('ERR '+x)});core._core_open();
  parentPort.on('message',q=>{out=[];core.ccall('core_call',null,['string'],[q]);parentPort.postMessage(out)});parentPort.postMessage('ready')}
else{
  const{Hunt,read,aim,verdict,NEVER}=await import(at('engine.js')),{fight,parse,BUILD_FILES}=await import(at('scene.js')),{NET}=await import(at('config.js'));
  const build=createHash('sha256').update(BUILD_FILES.map(f=>readFileSync(at(f),'utf8')).join('\n')).digest('hex').slice(0,4);
  const all=[],free=[],queue=[],pump=()=>{while(free.length&&queue.length){const w=free.pop();w.job=queue.shift();w.postMessage(w.job.q)}},ask=q=>new Promise(r=>{queue.push({q,r});pump()});
  await Promise.all(Array.from({length:Math.min(8,availableParallelism())},()=>new Promise(r=>{const w=new Worker(new URL(import.meta.url));all.push(w);w.on('message',m=>{if(m==='ready'){free.push(w);r()}else{const j=w.job;free.push(w);pump();j.r(m)}})})));
  const prizes=new Map(),cell=c=>`${c&31},${c>>5}`;
  for(const t of process.argv.slice(2)){const p=parse(t);if(!p){console.log('not a code:',t);continue}
    if(p.build!==build)console.log(`warning: the code is from build ${p.build}, this is ${build}`);
    const s=await fight(p.seed,ask,prizes),h=new Hunt(s,NET,p.seed,ask);while(!h.over)await h.step();
    const e=read(h.state),frame=x=>{let f=h.frames[0];for(const q of h.frames){if(q.t>x)break;f=q}return f};
    console.log(`== ${t}: ${verdict(e)}, health ${e.h.hp}, SP ${e.h.sp}, ${(e.t/1000).toFixed(1)} s`);
    for(let y=30;y>0;y--){let l='';for(let x=1;x<31;x++)l+=(s.rows[y]>>>x)&1?'#':x+y*32===s.mage?'M':h.frames[0].ms.some(m=>m.x===x&&m.y===y)?'S':'.';if(/[^#]/.test(l))console.log(String(y).padStart(2),l)}
    for(const q of h.shots){const f=frame(q.now),m=q.mail;console.log(String(q.now).padStart(6),`mage ${f.h.x},${f.h.y} hp ${f.h.hp} |`,f.ms.map(m=>m.hp?`${m.x},${m.y}:${m.hp}${m.awake?'':'z'}`:'dead').join(' '),'|',[[0,'walk'],[2,'FW'],[4,'walk']].filter(([k])=>m[k]<NEVER).map(([k,n])=>{const q=k===2&&aim(m[3]);return q&&q.level?`bolt ${q.level} at sting ${q.k}`:n+' '+cell(m[k+1])}).join(', '))}}
  for(const w of all)w.terminate()}
