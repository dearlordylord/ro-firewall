#!/bin/sh
# A queue of hunts that may be stopped at any moment and started again: every hunt is its own
# file, finished ones are skipped. usage: queue.sh DIR JOBS_FILE PARALLEL
# A job is "BATCH VARIANT SCENE SECONDS WHO SEED"; programs are in DIR/BATCH/. Stop: touch DIR/STOP
cd "$1" || exit 1
export JOB_SH='
out=res/$0/$1.w$4.s$5.$2.txt
[ -e STOP ] && exit 0
[ -s "$out" ] && exit 0
mkdir -p "res/$0"
./$0/$1 $2 1 $3 $4 $5 +RTS --threads 1 > "$out.tmp" 2>/dev/null && mv "$out.tmp" "$out"'
xargs -P "$3" -L 1 sh -c 'sh -c "$JOB_SH" "$0" "$@"' < "$2"
date >> finished.log
