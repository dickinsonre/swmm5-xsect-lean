#!/bin/sh
# Stage 4b engine checks (RDII). Usage: sh engine/rdii/run.sh <swmm>/src/solver   (EPA SWMM tag v5.2.4)
set -e
S=$1; D=engine/rdii; B=$(mktemp -d); mkdir -p $B/obj
CF="-O2 -fopenmp -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0 -I$S -I$S/include"
python3 $D/patch_rdii.py $S $B
for f in $S/*.c; do gcc $CF -c $f -o $B/obj/$(basename $f .c).o 2>/dev/null; done
O=$(ls $B/obj/*.o | grep -v -e /rdii.o -e /main.o)
gcc $CF $D/rdii_main.c $B/rdii_p.c $O -lm -o $B/rd
# deck: T K R wet_step_s gage_min area_ha storm_min [ia_max ia_rec ia_init]
while read T K R W G A M IA; do
  python3 $D/rdii_model.py $B/t.inp $T $K $R $W $G $A $M $IA
  $B/rd $B/t.inp $B/t.rpt $B/t.out $B/p.txt > /dev/null
  echo "T=$T K=$K R=$R wet=${W}s gage=${G}min storm=${M}min IA=[$IA]: $(lake env lean --run $D/rdii_check.lean $B/p.txt $((M / G)) 10)"
  grep -a -A4 "Rainfall Dependent I/I" $B/t.rpt | grep "RDII Ratio"
done <<DECKS
1 2 0.1 300 5 50 60
0.1 1 0.1 300 5 50 60
0.75 1 0.1 3600 60 50 60
0.75 1 0.1 3600 60 50 360
0.75 1.5 0.1 3600 60 50 360
0.2 1.5 0.1 900 15 50 15
0.05 1 0.1 300 5 50 10
1 2 0.1 300 5 50 120 5 2 0
0.5 3 0.05 600 10 0.05 60
DECKS
echo "== The Quiet Failure question: does RDII carry a continuity error of its own? =="
for v in base half; do python3 $D/cont_model.py $v $B/c_$v.inp; echo "$v: $($B/rd $B/c_$v.inp $B/c.rpt $B/c.out $B/p_$v.txt)"; done
python3 -c "
w=[l.split() for l in open('$B/p_base.txt') if l.startswith('T ')][0]; print('base: RDII produced (TotalRdiiVol) %.6f m3' % (float.fromhex(w[2])*0.0283168466))"
python3 $D/cont_model.py inflow $B/c_inflow.inp $B/p_base.txt; echo "inflow (base RDII flows as [INFLOWS]): $($B/rd $B/c_inflow.inp $B/c.rpt $B/c.out)"
python3 $D/cont_model.py none $B/c_none.inp; echo "none: $($B/rd $B/c_none.inp $B/c.rpt $B/c.out)"
echo "== Findings 10 and 23: three volumes side by side (m3), stock then with rain tagged by its own month =="
gcc $CF $D/rdii_main.c $B/rdii_m.c $O -lm -o $B/rdm
python3 $D/rdii3_check.py $B rd
python3 $D/rdii3_check.py $B rdm | tail -1
