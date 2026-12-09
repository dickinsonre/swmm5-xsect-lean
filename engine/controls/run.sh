#!/bin/sh
# Stage 6c engine checks (control rule timing). Usage: sh engine/controls/run.sh <swmm>/src/solver   (EPA SWMM tag v5.2.4)
set -e
S=$1; D=engine/controls; B=$(mktemp -d); mkdir -p $B/obj
CF="-O2 -fopenmp -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0 -I$S -I$S/include"
for f in $S/*.c; do gcc $CF -c $f -o $B/obj/$(basename $f .c).o 2>/dev/null; done
gcc $CF engine/lid/lid_main.c $(ls $B/obj/*.o | grep -v /main.o) -lm -o $B/swmm
echo "== Finding 15: IF SIMULATION TIME = T at different rule steps =="
for args in "0 0.1 5" "00:05:00 0.1 5" "00:05:00 0.25 5" "00:01:00 0.1 5" "00:01:00 0.11 5"; do
  python3 $D/ctl_model.py $B/ct.inp $args; $B/swmm $B/ct.inp $B/ct.rpt $B/ct.out
  set -- $args
  echo "RULE_STEP $1, TIME = $2 h, routing $3 s: actions $(grep -a -c 'R1 setting changed' $B/ct.rpt) $(grep -a -m1 'R1 setting changed' $B/ct.rpt | tr -s ' ') warnings: $(grep -a -c WARNING $B/ct.rpt)"
done
