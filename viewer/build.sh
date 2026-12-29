#!/bin/sh
# Replays fights with the Bend core and writes them for index.html.
set -e
cd "$(dirname "$0")"
mkdir -p ../build
bend trace.bend -o ../build/trace
../build/trace > ../build/trace.json
node -e '
const all=JSON.parse(require("fs").readFileSync("../build/trace.json")).filter(Boolean);
for(const f of all){f.shots.pop();f.frames.pop();f.views.pop();f.frames=f.frames.map(x=>x.slice(0,19));
 let last="";f.frames=f.frames.filter((x,i)=>{const k=x.slice(1).join();const keep=k!==last||i===f.frames.length-1;last=k;return keep});
 f.views.length=Math.min(f.views.length,Math.ceil(f.frames.at(-1)[0]/50)+2)}
require("fs").writeFileSync("fights.js","window.FIGHTS=[\n"+all.map(f=>JSON.stringify(f)).join(",\n")+"\n];\n")'
