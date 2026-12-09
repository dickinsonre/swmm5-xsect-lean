#!/bin/sh
# Buildup functions against their formulas at three dry steps, and nodal
# treatment (finding 30). Usage: sh engine/quality/bt_run.sh <swmm>/src/solver   (EPA SWMM tag v5.2.4)
set -e
S=$1; D=engine/quality; B=$(mktemp -d); mkdir -p $B/obj
CF="-O2 -fopenmp -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0 -I$S -I$S/include"
for f in $S/*.c; do gcc $CF -c $f -o $B/obj/$(basename $f .c).o 2>/dev/null; done
gcc $CF engine/ledger/ledger_main.c $(ls $B/obj/*.o | grep -v /main.o) -lm -o $B/swmm
echo "== buildup after 10 dry days on 10 ha, kg (analytic: POW 126.491, EXP 475.106, SAT 384.615) =="
for k in POW EXP SAT; do for st in 3600 21600 86400; do
  python3 $D/bt_model.py $B/b.inp buildup $k $st; $B/swmm $B/b.inp $B/b.rpt $B/b.out > /dev/null
  echo "$k, dry step $st s: $(grep -a -A12 'Runoff Quality Continuity' $B/b.rpt | grep 'Remaining Buildup' | awk '{print $NF}') kg"
done; done
echo "== treatment at a storage unit, 100 mg/L in at 0.2 m3/s; outfall TSS at the end, mass reacted, quality continuity =="
for k in REMOVAL CONCEN HRT; do for st in 5 30; do
  python3 $D/bt_model.py $B/t.inp treat $k $st; $B/swmm $B/t.inp $B/t.rpt $B/t.out > /dev/null
  echo "$k, routing step $st s: pond depth $(grep -a -A200 '<<< Node ST >>>' $B/t.rpt | grep -a '01/03/2026 00:00' | awk '{print $5}') m, outfall $(grep -a -A200 '<<< Node OUT >>>' $B/t.rpt | grep -a '01/03/2026 00:00' | awk '{print $NF}') mg/L; reacted $(grep -a -A14 'Quality Routing Continuity' $B/t.rpt | grep 'Mass Reacted' | awk '{print $NF}') kg; continuity $(grep -a -A14 'Quality Routing Continuity' $B/t.rpt | grep 'Continuity Error' | awk '{print $NF}') %"
done; done
echo "hand: REMOVAL 40 mg/L; CONCEN as asked 25 mg/L, steady-state formula at 456 m3: 0.0729 (5 s) and 0.431 (30 s); HRT at the final depth 0.228 m: 72.857 mg/L"
