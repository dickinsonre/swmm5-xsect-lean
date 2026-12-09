#!/bin/sh
# Dynamic wave benchmark (normal depth and M1 backwater by hand) and the Lean
# linkFlow / initNode checks. Usage: sh engine/benchmark/run.sh <swmm>/src/solver   (EPA SWMM tag v5.2.4)
set -e
S=$1; B=$(mktemp -d); mkdir -p $B/obj
CF="-O2 -fopenmp -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0 -I$S -I$S/include"
for f in $S/*.c; do gcc $CF -c $f -o $B/obj/$(basename $f .c).o 2>/dev/null; done
O="$(ls $B/obj/*.o | grep -v /main.o)"
gcc $CF engine/ledger/ledger_main.c $O -lm -o $B/swmm
echo "== dynamic wave against Manning and the standard step method =="
for q in 3.0 8.0; do python3 engine/benchmark/dw_bench.py $B/swmm $B $q; done
echo "== Lean linkFlow (head and depth lines) and initNode against every engine call =="
python3 engine/dynwave/patch_li.py $S $B
gcc $CF engine/ledger/ledger_main.c $B/dwflow_l.c $B/dynwave_i.c $(echo "$O" | grep -v -e /dwflow.o -e /dynwave.o) -lm -o $B/li
for d in "SLOT 5 0.35 8" "EXTRAN 5 0.5 1.6"; do
  python3 engine/slot/slot_model.py $B/s.inp $d; sed -i 's/END_TIME 06:00:00/END_TIME 02:00:00/' $B/s.inp
  OMP_NUM_THREADS=1 LPROBE=$B/l.txt NPROBE=$B/n.txt $B/li $B/s.inp $B/s.rpt $B/s.out > /dev/null
  cat $B/l.txt $B/n.txt > $B/p.txt; python3 engine/dynwave/li_rat.py $B/p.txt $B/p.rat
  echo "slot chain, $d:"; lake env lean --run engine/dynwave/check_li.lean $B/p.rat
done
python3 engine/hotstart/hs_model.py $B/h.inp 1 2 NONE x
OMP_NUM_THREADS=1 LPROBE=$B/l.txt NPROBE=$B/n.txt $B/li $B/h.inp $B/h.rpt $B/h.out > /dev/null
cat $B/l.txt $B/n.txt > $B/p.txt; python3 engine/dynwave/li_rat.py $B/p.txt $B/p.rat
echo "hotstart deck (storage, weir, orifice, runoff):"; lake env lean --run engine/dynwave/check_li.lean $B/p.rat
