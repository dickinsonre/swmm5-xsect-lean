#!/bin/sh
# Stage 3 engine checks. Usage: sh engine/runoff/run.sh <swmm>/src/solver   (EPA SWMM tag v5.2.4)
set -e
S=$1; D=engine/runoff; B=$(mktemp -d); mkdir -p $B/obj
CF="-O2 -fopenmp -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0 -I$S -I$S/include"
python3 $D/patch_runoff.py $S $B
for f in $S/*.c; do gcc $CF -c $f -o $B/obj/$(basename $f .c).o 2>/dev/null; done
gcc $CF $D/runoff_dump.c $B/obj/*.o -lm -o $B/rdump
O=$(ls $B/obj/*.o | grep -v -e /subcatch.o -e /infil.o)
gcc $CF -DCN $D/runoff_main.c $B/subcatch_c.c $B/infil_p.c $O -lm -o $B/count 2>/dev/null
gcc $CF -DCN $D/runoff_main.c $B/subcatch_f.c $B/infil_p.c $O -lm -o $B/fixed 2>/dev/null
cp $D/runoff_model.py $B/ && (cd $B && python3 runoff_model.py)
for t in horton ga cn; do
  $B/rdump $B/runoff_$t.inp $B/a.rpt $B/a.out > $B/r_$t.txt
  $B/rdump $B/runoff_${t}_shuffled.inp $B/b.rpt $B/b.out > $B/r_${t}_s.txt
  echo "$t, subcatchment lines shuffled: $(python3 engine/dynwave/compare_runs.py $B/r_$t.txt $B/r_${t}_s.txt)"
  echo "$t stock: $($B/count $B/runoff_$t.inp $B/c.rpt $B/c.out $B/cn_$t.txt)"
  grep -a -A9 "Runoff Quantity Continuity" $B/c.rpt | grep -E "Evaporation|Continuity Error"
  echo "$t with losses capped at the water available: $($B/fixed $B/runoff_$t.inp $B/f.rpt $B/f.out)"
  grep -a -A9 "Runoff Quantity Continuity" $B/f.rpt | grep -E "Evaporation|Continuity Error"
done
echo "== Lean curveNumber against every engine call =="
lake env lean --run $D/cn_check.lean $B/cn_cn.txt
