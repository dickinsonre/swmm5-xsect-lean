#!/bin/sh
# Build EPA SWMM 5.2.4 (stock) and 5.2.4 + the numbered test patches in patches/ as WASI WebAssembly.
#   sh wasm/build.sh <swmm-5.2.4 tree with src/solver> <work dir>
# Needs zig (pip install ziglang==0.13.0). Emscripten works too: see README.md.
T=$1; W=$2; H=$(cd "$(dirname "$0")" && pwd)
mkdir -p $W/stock $W/fixed
cp -r $T/src $W/stock/; cp -r $T/src $W/fixed/
sh $H/../patches/apply_and_test.sh $W/fixed $W/fixed/build > /dev/null || exit 1
for b in stock fixed; do
  S=$W/$b/src/solver
  python3 -m ziglang cc -target wasm32-wasi -O2 -fno-sanitize=undefined -s -include $H/wasi_compat.h \
    -D_WASI_EMULATED_SIGNAL -D_WASI_EMULATED_PROCESS_CLOCKS -lwasi-emulated-signal -lwasi-emulated-process-clocks \
    -I$H -I$S -I$S/include $S/*.c $H/wasi_compat.c $H/main_run.c -lm -o $H/swmm524_$b.wasm && echo "built wasm/swmm524_$b.wasm"
done
