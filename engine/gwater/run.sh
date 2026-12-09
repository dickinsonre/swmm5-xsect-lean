#!/bin/sh
# Stage 4c engine checks (groundwater). Usage: sh engine/gwater/run.sh <swmm>/src/solver   (EPA SWMM tag v5.2.4)
set -e
S=$1; D=engine/gwater; B=$(mktemp -d); mkdir -p $B/obj
CF="-O2 -fopenmp -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0 -I$S -I$S/include"
python3 $D/patch_gw.py $S $B
for f in $S/*.c; do gcc $CF -c $f -o $B/obj/$(basename $f .c).o 2>/dev/null; done
O=$(ls $B/obj/*.o | grep -v -e /gwater.o -e /main.o)
gcc $CF $D/gw_main.c $B/gwater_p.c $O -lm -o $B/gw
echo "== Finding 11: groundwater continuity against lateral-flow coefficient (hourly dry step) =="
for args in "0 0.001 1.5" "0 0.05 1.5" "0 1 1.5" "0 100 1" "20 10 1"; do
  python3 $D/gw_model.py $B/g.inp $args
  echo "deep loss, a1, b1 = $args: $($B/gw $B/g.inp $B/g.rpt $B/g.out); report: $(grep -a -A12 'Groundwater Continuity' $B/g.rpt | grep 'Continuity Error' | awk '{print $NF}') %"
done
echo "== the same aquifer (a1 = 1, b1 = 1.5) with shorter runoff steps =="
for ds in 01:00:00 00:15:00 00:05:00 00:01:00; do
  python3 $D/gw_model.py $B/g.inp 0 1 1.5
  w=$ds; [ $ds = 01:00:00 ] && w=00:05:00
  sed -i "s/^DRY_STEP 01:00:00/DRY_STEP $ds/; s/^WET_STEP 00:05:00/WET_STEP $w/" $B/g.inp
  $B/gw $B/g.inp $B/g.rpt $B/g.out > /dev/null
  echo "DRY_STEP $ds: groundwater continuity error $(grep -a -A12 'Groundwater Continuity' $B/g.rpt | grep 'Continuity Error' | awk '{print $NF}') %"
done
echo "== deep-loss cap: LowerLoss = MIN(coeff x lowerDepth/TotalDepth, lowerDepth/Tstep); the lateral cap uses lowerDepth x porosity =="
for args in "0 1 1.5 6 3" "20 1 1.5 6 3" "2000 1 1.5 6 0.5" "20000 1 1.5 6 0.5" "200000 1 1.5 6 0.5"; do
  python3 $D/gw_model.py $B/g.inp $args
  echo "deep loss, a1, b1, depth, water table = $args: $($B/gw $B/g.inp $B/g.rpt $B/g.out | tr '\n' ' '); report: $(grep -a -A12 'Groundwater Continuity' $B/g.rpt | grep 'Continuity Error' | awk '{print $NF}') %"
done
