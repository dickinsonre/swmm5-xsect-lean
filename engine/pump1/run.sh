#!/bin/sh
# Finding 37: a Type 1 pump on a junction whose fullVolume is 0 is never limited.
#   sh engine/pump1/run.sh <swmm>/src/solver
set -e
S=$1; D=engine/pump1; B=$(mktemp -d); mkdir -p $B/obj
CF="-O2 -fopenmp -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0 -I$S -I$S/include"
for f in $S/*.c; do gcc $CF -c $f -o $B/obj/$(basename $f .c).o 2>/dev/null; done
python3 $D/patch_pump1.py $S $B
gcc $CF engine/ledger/ledger_main.c $(ls $B/obj/*.o | grep -v /main.o) -lm -o $B/stock
gcc $CF engine/ledger/ledger_main.c $B/dynwave_p1.c $(ls $B/obj/*.o | grep -v -e /main.o -e /dynwave.o) -lm -o $B/fixed
for c in "0 0" "0 0.02" "2 0" "2 0.02"; do
  set -- $c
  python3 $D/pump1_model.py $B/p.inp $1 $2
  for e in stock fixed; do
    $B/$e $B/p.inp $B/p.rpt $B/p.out > /dev/null
    r=$(sed -n '/Flow Routing Continuity/,/Continuity Error/p' $B/p.rpt | awk '/External Inflow/{i=$5} /External Outflow/{o=$5} /Continuity Error/{e=$5} END{printf "inflow %s ML, outflow %s ML, routing continuity %s %%", i, o, e}')
    v=$(awk '/Pumping Summary/{f=1} f&&/^  -+$/{n++} f&&n>=2&&$1=="P1"{print "P1 on " $2 "% of the time, max " $6 " m3/s, pumped " $7 " ML"; exit}' $B/p.rpt)
    echo "wet well max depth $1 m, inflow $2 m3/s, $e: $r; $v"
  done
done
