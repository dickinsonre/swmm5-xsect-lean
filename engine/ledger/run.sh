#!/bin/sh
# Water ledgers (m3) for findings 8, 11 and 12, each traced to the percentage
# the report prints. Usage: sh engine/ledger/run.sh <swmm>/src/solver   (EPA SWMM tag v5.2.4)
set -e
S=$1; D=engine; B=$(mktemp -d); mkdir -p $B/obj
CF="-O2 -fopenmp -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0 -I$S -I$S/include"
for f in $S/*.c; do gcc $CF -c $f -o $B/obj/$(basename $f .c).o 2>/dev/null; done
O="$(ls $B/obj/*.o | grep -v /main.o)"
L=$D/ledger/ledger_main.c
python3 $D/runoff/patch_runoff.py $S $B
python3 $D/lid/patch_lid.py $S $B > /dev/null
gcc $CF $L $O -lm -o $B/stock
gcc $CF $L $B/subcatch_f.c $(echo "$O" | grep -v /subcatch.o) -lm -o $B/fix8
gcc $CF $L $B/lidproc_f.c $(echo "$O" | grep -v /lidproc.o) -lm -o $B/fix12
cp $D/runoff/runoff_model.py $B/ && (cd $B && python3 runoff_model.py > /dev/null)
echo "== Finding 8: Horton, 8 subcatchments, 3 days. Stock, then the double-charged evaporation taken back =="
for e in stock fix8; do echo "-- $e"; $B/$e $B/runoff_horton.inp $B/a.rpt $B/a.out | grep RUNOFF
  echo "report: $(grep -a -A9 'Runoff Quantity Continuity' $B/a.rpt | grep 'Continuity Error')"; done
echo "== Finding 11: groundwater, a1 = 1, b1 = 1.5, hourly dry step =="
python3 $D/gwater/gw_model.py $B/g.inp 0 1 1.5
$B/stock $B/g.inp $B/g.rpt $B/g.out | grep GWATER
echo "report: $(grep -a -A12 'Groundwater Continuity' $B/g.rpt | grep 'Continuity Error')"
echo "== Finding 12: rooftop disconnection, roughness 0, 500 m2 LID on a 1 ha subcatchment =="
python3 - $D/lid $B <<'PY'
import sys; sys.path.insert(0, sys.argv[1]); import lid_model as m
m.make(sys.argv[2] + "/rd.inp", 300, only=["RD"])
PY
sed "s/^L_RD  SURFACE 50 0.0 0.1 1.0 5/L_RD  SURFACE 50 0.0 0 1.0 5/" $B/rd.inp > $B/rd0.inp
for e in stock fix12; do echo "-- $e"; $B/$e $B/rd0.inp $B/r.rpt $B/r.out | grep RUNOFF
  echo "LID row (mm): $(grep -a -A12 'LID Performance Summary' $B/r.rpt | grep '^  S_RD' | tr -s ' ')"
  echo "report: $(grep -a -A10 'Runoff Quantity Continuity' $B/r.rpt | grep 'Continuity Error')"; done
