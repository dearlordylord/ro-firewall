#!/bin/sh
# usage: build.sh DIR SCENE...   Pack recorded hunts (DIR/SCENE.0.json, see tools/try.sh) for index.html.
# The empty end after the last kill is cut off.
set -e
dir=$(cd "$1" && pwd); shift
cd "$(dirname "$0")"
node -e '
const fs=require("fs"),[dir,...ids]=process.argv.slice(1);
const alive=x=>{let n=0;for(let i=0;i+8<x[10].length;i+=9)n+=x[10][i+5]>0;return n};
const all=ids.map(s=>{const f=JSON.parse(fs.readFileSync(`${dir}/${s}.0.json`));let fr=f.frames.filter(Array.isArray);
 const left=alive(fr.at(-1)),end=fr.find(x=>alive(x)===left)[0]+2000;fr=fr.filter(x=>x[0]<=end);
 let last="";f.frames=fr.filter((x,i,a)=>{const k=JSON.stringify(x.slice(1));const keep=k!==last||i>=a.length-1;last=k;return keep});
 f.shots=f.shots.filter(x=>Array.isArray(x)&&x[0]<=end);f.views.length=Math.min(f.views.length,Math.ceil(end/50)+2);return f});
fs.writeFileSync("hunts.js","window.HUNTS=[\n"+all.map(f=>JSON.stringify(f)).join(",\n")+"\n];\n")' "$dir" "$@"
