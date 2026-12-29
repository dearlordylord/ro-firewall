#!/bin/sh
# usage: build.sh SECONDS SCENE...   Records hunts by the agent and by the rule for index.html.
set -e
cd "$(dirname "$0")"
mkdir -p ../../build/hunts
bend trace.bend -o ../../build/hunt_trace
seconds=$1; shift
for s in "$@"; do for who in 0 1; do echo "$s $who"; done; done |
  xargs -P ${JOBS:-4} -L 1 sh -c '../../build/hunt_trace "$0" '"$seconds"' "$1" +RTS --threads 1 > ../../build/hunts/$0.$1.json'
node -e '
const fs=require("fs"),places=[...fs.readFileSync("../../src/scenes.bend","utf8").matchAll(/^# (gl_\w+|\w+) at /gm)].map(m=>m[1]);
const all=process.argv.slice(1).flatMap(s=>[0,1].map(w=>{const f=JSON.parse(fs.readFileSync(`../../build/hunts/${s}.${w}.json`));f.place=places[s];let last="";
 f.frames=f.frames.filter((x,i,a)=>{if(!Array.isArray(x))return false;const k=JSON.stringify(x.slice(1));const keep=k!==last||i>=a.length-2;last=k;return keep});return f}));
fs.writeFileSync("hunts.js","window.HUNTS=[\n"+all.map(f=>JSON.stringify(f)).join(",\n")+"\n];\n")' "$@"
