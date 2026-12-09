#!/bin/sh
# Stage 5b engine checks (snow). Usage: sh engine/snow/run.sh <swmm>/src/solver   (EPA SWMM tag v5.2.4)
set -e
S=$1; D=engine/snow; B=$(mktemp -d); mkdir -p $B/obj
CF="-O2 -fopenmp -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0 -I$S -I$S/include"
python3 $D/patch_snow.py $S $B
for f in $S/*.c; do gcc $CF -c $f -o $B/obj/$(basename $f .c).o 2>/dev/null; done
O=$(ls $B/obj/*.o | grep -v -e /snow.o -e /main.o)
gcc $CF $D/sn_main.c $B/snow_p.c $O -lm -o $B/snp
for args in "300 3600 0" "60 3600 0" "300 3600 1" "60 60 1"; do
  python3 $D/snow_model.py $B/sn.inp $args
  $B/snp $B/sn.inp $B/sn.rpt $B/sn.out $B/snprobe.txt
  echo "wet, dry step, plowing = $args: runoff continuity $(grep -a -A14 'Runoff Quantity Continuity' $B/sn.rpt | grep 'Continuity Error' | awk '{print $NF}') %; $(lake env lean --run $D/sn_check.lean $B/snprobe.txt)"
done
