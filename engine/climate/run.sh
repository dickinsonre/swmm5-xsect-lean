#!/bin/sh
# Stage 7a engine checks (rain gages and climate). Usage: sh engine/climate/run.sh <swmm>/src/solver   (EPA SWMM tag v5.2.4)
set -e
S=$1; D=engine/climate; B=$(mktemp -d); mkdir -p $B/obj
CF="-O2 -fopenmp -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0 -I$S -I$S/include"
for f in $S/*.c; do gcc $CF -c $f -o $B/obj/$(basename $f .c).o 2>/dev/null; done
gcc $CF engine/lid/lid_main.c $(ls $B/obj/*.o | grep -v /main.o) -lm -o $B/swmm
python3 $D/climate_model.py $B
cd $B
echo "== Rain gages: total precipitation (mm) =="
for m in sparse dense dense7; do ./swmm $m.inp $m.rpt $m.out
  echo "$m: $(grep -a 'Total Precipitation' $m.rpt | awk '{print $NF}')  $(grep -a -m1 WARNING $m.rpt)"; done
echo "== Finding 20: negative monthly evaporation adjustment =="
for m in adj0 adjneg; do ./swmm $m.inp $m.rpt $m.out
  echo "$m: evaporation $(grep -a 'Evaporation Loss' $m.rpt | head -1 | awk '{print $NF}') mm, surface runoff $(grep -a 'Surface Runoff' $m.rpt | awk '{print $NF}') mm, continuity $(grep -a -A12 'Runoff Quantity Continuity' $m.rpt | grep 'Continuity Error' | awk '{print $NF}') %"; done
echo "== Finding 21: Hargreaves evaporation in June =="
for lat in 60 70; do ./swmm harg$lat.inp h.rpt h.out
  echo "latitude $lat: evaporation $(grep -a 'Evaporation Loss' h.rpt | head -1 | awk '{print $NF}') mm, surface runoff $(grep -a 'Surface Runoff' h.rpt | awk '{print $NF}') mm, continuity $(grep -a -A12 'Runoff Quantity Continuity' h.rpt | grep 'Continuity Error' | awk '{print $NF}') %, warnings/errors: $(grep -a -c -E 'WARNING|ERROR' h.rpt)"; done
