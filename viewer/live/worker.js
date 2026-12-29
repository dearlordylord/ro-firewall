import Core from './core.mjs';
let out=[];
const core=await Core({print:x=>out.push(x),printErr:x=>out.push('ERR '+x)});
core._core_open();
onmessage=({data})=>{out=[];core.ccall('core_call',null,['string'],[data]);postMessage(out)};
postMessage('ready');
