#!/bin/sh
# Stage 5b engine checks (LID). Usage: sh engine/lid/run.sh <swmm>/src/solver   (EPA SWMM tag v5.2.4)
set -e
S=$1; D=engine/lid; B=$(mktemp -d); mkdir -p $B/obj
CF="-O2 -fopenmp -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0 -I$S -I$S/include"
python3 $D/patch_lid.py $S $B
for f in $S/*.c; do gcc $CF -c $f -o $B/obj/$(basename $f .c).o 2>/dev/null; done
O=$(ls $B/obj/*.o | grep -v -e /lidproc.o -e /main.o)
gcc $CF $D/lid_main.c $B/obj/lidproc.o $O -lm -o $B/stock
gcc $CF $D/lid_main.c $B/lidproc_f.c $O -lm -o $B/fixed
python3 $D/lid_model.py $B/lid.inp 300
$B/stock $B/lid.inp $B/a.rpt $B/a.out
echo "== Eight LID types, 10 days: LID continuity error (%) =="
grep -a -A16 "LID Performance Summary" $B/a.rpt | grep "^  S_" | awk '{printf "%s %s  ", $2, $NF}'; echo
echo "runoff continuity $(grep -a -A14 'Runoff Quantity Continuity' $B/a.rpt | grep 'Continuity Error' | awk '{print $NF}') %"
$B/fixed $B/lid.inp $B/b.rpt $B/b.out; cmp $B/a.out $B/b.out && echo "fixed engine: .out byte-identical on this deck"
echo "== Finding 12: rooftop disconnection by surface roughness (mm over the 10 days) =="
python3 - $D $B <<'PY'
import sys; sys.path.insert(0, sys.argv[1]); import lid_model as m
m.make(sys.argv[2] + "/rd.inp", 300, only=["RD"])
PY
for n in 0.1 0.01 0; do
  sed "s/^L_RD  SURFACE 50 0.0 0.1 1.0 5/L_RD  SURFACE 50 0.0 $n 1.0 5/" $B/rd.inp > $B/rd_n.inp
  for e in stock fixed; do $B/$e $B/rd_n.inp $B/r.rpt $B/r.out
    echo "n = $n, $e: $(grep -a -A12 'LID Performance Summary' $B/r.rpt | grep '^  S_RD' | awk '{print "inflow",$3,"surface outflow",$6,"drain",$7,"final storage",$9,"continuity",$10}')"; done
done
