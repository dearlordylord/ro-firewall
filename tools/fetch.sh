#!/bin/sh
# usage: fetch.sh BATCH   Bring results of a batch home. Reads the server's address and key from SERVER_DIR.
d=${SERVER_DIR:?set SERVER_DIR}; mkdir -p build/res
ssh -n -i "$d/key" -o IdentitiesOnly=yes -o UserKnownHostsFile="$d/known_hosts" -o ConnectTimeout=15 "node@$(cat "$d/ip")" \
  "cd ~/ro-firewall/res && find $1 -name '*.txt' | tar cf - -T -" | tar xf - -C build/res
