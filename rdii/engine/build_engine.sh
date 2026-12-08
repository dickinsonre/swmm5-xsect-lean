#!/bin/sh
# Build stock EPA SWMM 5.2.4 (tag v5.2.4, commit 7952ca8) for the engine check.
# _FORTIFY_SOURCE is switched off because gcc -O2 on Ubuntu 24 otherwise aborts the 5.2.4 CLI
# at "Retrieving project data" (see finding 4 in the top-level README).
set -e
SRC=${1:?path to a checkout of USEPA/Stormwater-Management-Model at v5.2.4}
OUT=${2:-./swmm524}
gcc -O2 -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0 -w -I"$SRC/src/solver" -I"$SRC/src/solver/include" \
    "$SRC"/src/solver/*.c "$SRC/src/run/main.c" -lm -o "$OUT"
echo "built $OUT"
