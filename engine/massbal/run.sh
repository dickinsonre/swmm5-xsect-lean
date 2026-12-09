#!/bin/sh
# Stage 7b engine check (the continuity error's 1 ft3 cut-off). Usage: sh engine/massbal/run.sh <swmm>/src/solver
set -e
S=$1; D=engine/massbal; B=$(mktemp -d); mkdir -p $B/obj
CF="-O2 -fopenmp -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0 -I$S -I$S/include"
for f in $S/*.c; do gcc $CF -c $f -o $B/obj/$(basename $f .c).o 2>/dev/null; done
python3 engine/rdii/patch_rdii.py $S $B
gcc $CF engine/rdii/rdii_main.c $B/rdii_p.c $(ls $B/obj/*.o | grep -v -e /rdii.o -e /main.o) -lm -o $B/rd
echo "== Finding 22: a lab flume (three 2 m pipes, 50 mm, 0.5 L/s for 5 min) =="
$B/rd $D/lab_flume.inp $B/lab.rpt $B/lab.out
echo "report: $(grep -a -A14 'Flow Routing Continuity' $B/lab.rpt | grep 'Continuity Error')"
