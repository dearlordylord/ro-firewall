#!/bin/sh
# usage: SERVER_DIR=... try.sh NAME SECONDS SCENE...   Record hunts of the agent on the server
# into build/try/NAME and audit how they look.
d=${SERVER_DIR:?set SERVER_DIR}; name=$1; t=$2; shift 2
o="-i $d/key -o IdentitiesOnly=yes -o UserKnownHostsFile=$d/known_hosts -o ConnectTimeout=15"; h="node@$(cat "$d/ip")"
mkdir -p "build/try/$name"
bend viewer/map/trace.bend -o "build/try/$name/trace" || exit 1
ssh -n $o "$h" "mkdir -p ~/ro-firewall/try/$name" && scp -q $o "build/try/$name/trace" "$h:ro-firewall/try/$name/" || exit 1
ssh -n $o "$h" "cd ~/ro-firewall/try/$name && printf '%s\n' $* | xargs -P 16 -I{} sh -c 'timeout 100 ./trace {} $t 0 +RTS --threads 1 > {}.tmp && mv {}.tmp {}.0.json'; tar czf - *.json" | tar xzf - -C "build/try/$name"
python3 bench/audit.py $(ls build/try/"$name"/*.json | sort -V)
