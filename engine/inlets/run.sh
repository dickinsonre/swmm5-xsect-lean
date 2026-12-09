#!/bin/sh
# Stage 6d engine checks (street inlets). Usage: sh engine/inlets/run.sh <swmm>/src/solver   (EPA SWMM tag v5.2.4)
set -e
S=$1; D=engine/inlets; B=$(mktemp -d); mkdir -p $B/obj
CF="-O2 -fopenmp -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0 -I$S -I$S/include"
python3 $D/patch_inlet.py $S $B
for f in $S/*.c; do gcc $CF -c $f -o $B/obj/$(basename $f .c).o 2>/dev/null; done
O=$(ls $B/obj/*.o | grep -v -e /main.o -e /inlet.o)
gcc $CF $D/inlet_main.c $B/obj/inlet.o $O -lm -o $B/stock
gcc $CF $D/inlet_main.c $B/inlet_f.c $O -lm -o $B/fixed
echo "== Finding 16: on-grade grate, street flow ramped to 1.5 m3/s, 1 s steps, 2 h =="
for args in "0.02 P_BAR-50" "0.20 P_BAR-50" "0.15 GENERIC" "0.20 GENERIC"; do
  python3 $D/inlet_model.py $B/in.inp $args
  for e in stock fixed; do $B/$e $B/in.inp $B/in.rpt $B/in.out > $B/in.txt
    echo "street slope, grate = $args, $e: $(python3 -c "
r = [tuple(map(float, l.split())) for l in open('$B/in.txt')]
print('captured min %.4f m3/s, steps with negative capture %d, captured volume %.1f m3' % (min(x[2] for x in r), sum(1 for x in r if x[2] < -1e-9), sum(x[2] for x in r)))"); flow continuity $(grep -a -A14 'Flow Routing Continuity' $B/in.rpt | grep 'Continuity Error' | awk '{print $NF}') %"
  done
done
