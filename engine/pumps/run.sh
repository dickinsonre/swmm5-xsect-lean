#!/bin/sh
# Finding 6 regression suite: shared wet-well pumps. Usage: sh engine/pumps/run.sh <swmm>/src/solver   (EPA SWMM tag v5.2.4)
# Wet well as a junction and as a storage unit; one pump (control), two pumps
# in each order, with a gravity overflow weir, with head (type 3) curves;
# three competing pumps, alone and with the gravity weir; SMALL curves
# (0.03 + 0.02 + 0.01 m3/s) are below the 0.10 m3/s peak, so the weir spills.
# Expected, stock: overdraw at every step with two pumps; fixed (first come,
# first served) and prop (proportional, order free): imbalance 0.000 m3.
set -e
S=$1; D=engine/pumps; B=$(mktemp -d); mkdir -p $B/obj
CF="-O2 -fopenmp -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0 -I$S -I$S/include"
python3 $D/patch_pumps.py $S $B
for f in $S/*.c; do gcc $CF -c $f -o $B/obj/$(basename $f .c).o 2>/dev/null; done
gcc $CF $D/pump_main.c $(ls $B/obj/*.o | grep -v /main.o) -lm -o $B/stock
gcc $CF $D/pump_main.c $B/dynwave_f.c $(ls $B/obj/*.o | grep -v -e /main.o -e /dynwave.o) -lm -o $B/fixed
gcc $CF $D/pump_main.c $B/dynwave_p.c $(ls $B/obj/*.o | grep -v -e /main.o -e /dynwave.o) -lm -o $B/prop
for ww in JUNCTION STORAGE; do
  for cfg in "P1 1 0 FLAT" "P1 2 0 FLAT" "P2 2 0 FLAT" "P1 2 1 FLAT" "P1 2 0 HEAD" "P1 3 0 FLAT" "P2 3 1 FLAT" "P1 3 0 HEAD" "P1 3 1 SMALL"; do
    python3 $D/pump_model.py $B/pm.inp $ww $cfg
    set -- $cfg
    for e in stock fixed prop; do
      echo "$ww wet well, $2 pump(s), $1 first, gravity overflow $3, $4 curves, $e: $($B/$e $B/pm.inp $B/a.rpt $B/a.out)"
    done
  done
done
echo "== order check: pump P1's flow, P1 listed first against P2 listed first =="
gcc $CF $D/order_main.c $(ls $B/obj/*.o | grep -v /main.o) -lm -o $B/os
gcc $CF $D/order_main.c $B/dynwave_f.c $(ls $B/obj/*.o | grep -v -e /main.o -e /dynwave.o) -lm -o $B/of
gcc $CF $D/order_main.c $B/dynwave_p.c $(ls $B/obj/*.o | grep -v -e /main.o -e /dynwave.o) -lm -o $B/op
for ww in JUNCTION STORAGE; do for e in os of op; do
  for o in P1 P2; do python3 $D/pump_model.py $B/o_$o.inp $ww $o 2 0 FLAT; $B/$e $B/o_$o.inp $B/a.rpt $B/a.out | awk '{print $3}' > $B/$o.txt; done
  echo "$ww, $e (os stock, of first come, op proportional): P1 flow differs in $(paste $B/P1.txt $B/P2.txt | awk '$1!=$2' | wc -l) of $(wc -l < $B/P1.txt) steps"
done; done
