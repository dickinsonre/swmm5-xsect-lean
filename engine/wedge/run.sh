#!/bin/sh
# Finding 40: water booked at a conduit's outfall end moves with the outfall stage
# with no booked flow. Builds stock and stock + the experimental outfall-end booking.
#   sh engine/wedge/run.sh <swmm>/src/solver
set -e
S=$1; D=engine/wedge; B=$(mktemp -d); mkdir -p $B/obj
CF="-O2 -fopenmp -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0 -I$S -I$S/include"
for f in $S/*.c; do gcc $CF -c $f -o $B/obj/$(basename $f .c).o 2>/dev/null; done
python3 $D/patch_outfallend.py $S $B
gcc $CF engine/ledger/ledger_main.c $(ls $B/obj/*.o | grep -v /main.o) -lm -o $B/stock
gcc $CF engine/ledger/ledger_main.c $B/routing_oe.c $(ls $B/obj/*.o | grep -v -e /main.o -e /routing.o) -lm -o $B/fixed
for c in "10 1.2 0.2" "10 0.2 1.2" "0.1 1.2 0.2" "0.1 0.2 1.2"; do for v in outfall junction; do
  python3 $D/wedge_model.py $B/w.inp $c $v; r=""
  for e in stock fixed; do $B/$e $B/w.inp $B/w.rpt $B/w.out > /dev/null
    r="$r $(sed -n '/Flow Routing Continuity/,/Continuity Error/p' $B/w.rpt | awk '/Continuity Error/{print $NF}')%"; done
  echo "drop m, stage from, to: $c, conduit ends at $v | stock / outfall-end booking:$r"
done; done
