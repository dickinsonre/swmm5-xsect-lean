#!/bin/sh
# Kinematic wave Newton solve, flow dividers, and finding 28 (a KW conduit at
# capacity passes its whole inflow on while the node floods the excess).
# Usage: sh engine/kinwave/run.sh <swmm>/src/solver   (EPA SWMM tag v5.2.4)
set -e
S=$1; D=engine/kinwave; B=$(mktemp -d); mkdir -p $B/obj
CF="-O2 -fopenmp -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0 -I$S -I$S/include"
for f in $S/*.c; do gcc $CF -c $f -o $B/obj/$(basename $f .c).o 2>/dev/null; done
O="$(ls $B/obj/*.o | grep -v -e /main.o -e /kinwave.o)"
python3 $D/patch_kw.py $S $B
gcc $CF $D/kw_main.c $B/kinwave_k.c $O -lm -o $B/kw
gcc $CF $D/kw_main.c $B/kinwave_f.c $O -lm -o $B/kwf
gcc $CF $D/kw_ledger.c $B/obj/kinwave.o $O -lm -o $B/ls
gcc $CF $D/kw_ledger.c $B/kinwave_f.c $O -lm -o $B/lf
echo "== Newton solve and dividers: five shapes, inflow peaking at 0.5, 0.8 and 1.8 m3/s =="
for st in 30 60; do for dt in CUTOFF OVERFLOW TABULAR WEIR; do for pk in 0.5 1.8; do
  python3 $D/kw_model.py $B/k.inp $dt $st $pk
  echo "$dt divider, step $st s, peak $pk:"; $B/kw $B/k.inp $B/k.rpt $B/k.out
done; done; done
echo "== Finding 28: routing continuity and per-conduit ledgers, stock and fixed =="
for pk in 0.5 0.8 1.8; do
  python3 $D/kw_model.py $B/k.inp CUTOFF 30 $pk
  echo "peak $pk, stock: $($B/kw $B/k.inp $B/k.rpt $B/k.out | head -1 | sed 's/.*; //')"; $B/ls $B/k.inp $B/k.rpt $B/k.out
  echo "peak $pk, fixed: $($B/kwf $B/k.inp $B/k.rpt $B/k.out | head -1 | sed 's/.*; //')"; $B/lf $B/k.inp $B/k.rpt $B/k.out
done
