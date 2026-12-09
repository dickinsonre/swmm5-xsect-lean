#!/bin/sh
# Report writer against the binary output. Usage: sh engine/report/run.sh <swmm>/src/solver   (EPA SWMM tag v5.2.4)
# Two decks: the hotstart deck (runoff, groundwater, TSS, a pond, a weir and an
# orifice, 2 days) and the slot chain run to flooding.
set -e
S=$1; B=$(mktemp -d); mkdir -p $B/obj
CF="-O2 -fopenmp -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0 -I$S -I$S/include"
for f in $S/*.c; do gcc $CF -c $f -o $B/obj/$(basename $f .c).o 2>/dev/null; done
gcc $CF engine/ledger/ledger_main.c $(ls $B/obj/*.o | grep -v /main.o) -lm -o $B/swmm
python3 engine/hotstart/hs_model.py $B/h.inp 1 3 NONE x
$B/swmm $B/h.inp $B/h.rpt $B/h.out > /dev/null
echo "== hotstart deck =="; python3 engine/report/rpt_check.py $B/h.rpt $B/h.out
python3 engine/slot/slot_model.py $B/s.inp EXTRAN 5 0.5 1.6
sed -i 's/^LINKS NONE/LINKS ALL/; s/^NODES ALL/NODES ALL/; s/^REPORT_STEP 00:01:00/REPORT_STEP 00:05:00/' $B/s.inp
$B/swmm $B/s.inp $B/s.rpt $B/s.out > /dev/null
echo "== slot chain, flooding =="; python3 engine/report/rpt_check.py $B/s.rpt $B/s.out
