#!/bin/sh
# Finding 33: vegetative swale outflow against its own water balance.
# Usage: sh engine/swale/run.sh <swmm>/src/solver   (EPA SWMM tag v5.2.4)
set -e
S=$1; D=engine/swale; B=$(mktemp -d); mkdir -p $B/obj
CF="-O2 -fopenmp -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0 -I$S -I$S/include"
for f in $S/*.c; do gcc $CF -c $f -o $B/obj/$(basename $f .c).o 2>/dev/null; done
python3 $D/patch_swale.py $S $B
gcc $CF engine/ledger/ledger_main.c $(ls $B/obj/*.o | grep -v /main.o) -lm -o $B/stock
gcc $CF engine/ledger/ledger_main.c $B/lidproc_s.c $(ls $B/obj/*.o | grep -v -e /main.o -e /lidproc.o) -lm -o $B/fixed
for side in 1 4 8; do for wet in 1 5 15 30; do
  python3 $D/swale_model.py $B/s.inp $side $wet
  for e in stock fixed; do $B/$e $B/s.inp $B/$e.rpt $B/$e.out > /dev/null; done
  echo "side slope $side, wet step $wet min: runoff continuity $(grep -a -A10 'Runoff Quantity Continuity' $B/stock.rpt | grep 'Continuity Error' | awk '{print $NF}') % stock, $(grep -a -A10 'Runoff Quantity Continuity' $B/fixed.rpt | grep 'Continuity Error' | awk '{print $NF}') % balanced; surface runoff $(grep -a -A10 'Runoff Quantity Continuity' $B/stock.rpt | grep 'Surface Runoff' | awk '{print $NF}') / $(grep -a -A10 'Runoff Quantity Continuity' $B/fixed.rpt | grep 'Surface Runoff' | awk '{print $NF}') mm of $(grep -a -A10 'Runoff Quantity Continuity' $B/fixed.rpt | grep 'Total Precip' | awk '{print $NF}') mm rain"
done; done
