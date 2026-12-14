#!/bin/sh
# Finding 39 (Caleb Buahin's NUM-09): a junction drained only by outlets freezes
# under EXTRAN and loses its net inflow; and IO-34 (rule settings outside range).
#   sh engine/frozen/run.sh <swmm>/src/solver
set -e
S=$1; D=engine/frozen; B=$(mktemp -d); mkdir -p $B/obj
CF="-O2 -fopenmp -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0 -I$S -I$S/include"
for f in $S/*.c; do gcc $CF -c $f -o $B/obj/$(basename $f .c).o 2>/dev/null; done
python3 $D/patch_num09.py $S $B
gcc $CF engine/ledger/ledger_main.c $(ls $B/obj/*.o | grep -v /main.o) -lm -o $B/stock
gcc $CF engine/ledger/ledger_main.c $B/dynwave_num09.c $(ls $B/obj/*.o | grep -v -e /main.o -e /dynwave.o) -lm -o $B/fixed
for c in "0.02 0.5 EXTRAN" "0.02 0 EXTRAN" "0.10 0.5 EXTRAN" "0.02 0.5 SLOT" "0.02 0.5 EXTRAN pipe"; do
  python3 $D/frozen_model.py $B/f.inp $c; r=""
  for e in stock fixed; do $B/$e $B/f.inp $B/f.rpt $B/f.out > /dev/null
    r="$r $(sed -n '/Flow Routing Continuity/,/Continuity Error/p' $B/f.rpt | awk '/Continuity Error/{print $NF}')%"
    r="$r (J1 max $(sed -n '/Node Depth Summary/,/Node Inflow/p' $B/f.rpt | awk '$1=="J1"{print $4}') m)"; done
  echo "outlet coeff, J1 start depth, surcharge method: $c | stock / fixed:$r"
done
