#!/bin/sh
# Build core.mjs, the Bend core as WebAssembly in one file. Needs Emscripten (emcc) on the path.
set -e
cd "$(dirname "$0")"
mkdir -p ../../build
bend core.bend -o ../../build/core.c
python3 ../../tools/wasm_port.py ../../build/core.c ../../build/core_wasm.c
emcc -O3 -mtail-call -w ../../build/core_wasm.c -o core.mjs -lm -sINITIAL_MEMORY=112MB -sSTACK_SIZE=4MB \
  -sENVIRONMENT=web,worker,node -sMODULARIZE -sEXPORT_ES6 -sSINGLE_FILE -sINVOKE_RUN=0 -sEXIT_RUNTIME=0 \
  -sEXPORTED_RUNTIME_METHODS=ccall --no-entry
