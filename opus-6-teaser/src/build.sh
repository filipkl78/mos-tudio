#!/bin/sh
# Usage: ISPC=/path/to/ispc ./build.sh [outdir]
set -e
cd "$(dirname "$0")"; OUT="${1:-../build}"; mkdir -p "$OUT"
pids=""
for k in worlds particles post; do
  "${ISPC:-ispc}" $k.ispc -O3 --target="${ISPC_TARGET:-host}" --math-lib=fast --opt=fast-math --pic --wno-perf -o "$OUT/$k.o" & pids="$pids $!"
done
for p in $pids; do wait "$p"; done
g++ -O3 -march=native -ffast-math -fPIC -shared splat.cpp "$OUT"/worlds.o "$OUT"/particles.o "$OUT"/post.o -o "$OUT/libteaser.so"
