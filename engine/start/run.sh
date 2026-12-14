#!/bin/sh
# Finding 38: a conduit's starting volume is booked differently from the way the
# dynamic wave solver books it, so the first step creates water.
#   sh engine/start/run.sh <swmm>/src/solver
set -e
S=$1; D=engine/start; B=$(mktemp -d); mkdir -p $B/obj
CF="-O2 -fopenmp -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0 -I$S -I$S/include"
for f in $S/*.c; do gcc $CF -c $f -o $B/obj/$(basename $f .c).o 2>/dev/null; done
python3 $D/patch_start.py $S $B
O=$(ls $B/obj/*.o | grep -v -e /main.o -e /dwflow.o -e /flowrout.o)
gcc $CF engine/ledger/ledger_main.c $(ls $B/obj/*.o | grep -v /main.o) -lm -o $B/stock
gcc $CF engine/ledger/ledger_main.c $B/dwflow_s.c $B/flowrout_s.c $O -lm -o $B/fixed
for sm in EXTRAN SLOT; do for c in "1.0 0" "2.0 0" "1.0 0.5" "2.0 0.5"; do
  set -- $c; python3 $D/start_model.py $B/s.inp $1 $sm $2; r=""
  for e in stock fixed; do $B/$e $B/s.inp $B/s.rpt $B/s.out > /dev/null
    r="$r $(sed -n '/Flow Routing Continuity/,/Continuity Error/p' $B/s.rpt | awk '/Continuity Error/{print $NF}')%"; done
  echo "$sm start $1 m, drop $2 m per pipe:$r"
done; done
