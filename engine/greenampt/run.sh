#!/bin/sh
# Stage 4a engine checks (Green-Ampt). Usage: sh engine/greenampt/run.sh <swmm>/src/solver   (EPA SWMM tag v5.2.4)
set -e
S=$1; D=engine/greenampt; B=$(mktemp -d); mkdir -p $B/obj
CF="-O2 -fopenmp -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0 -I$S -I$S/include"
python3 $D/patch_ga.py $S $B
for f in $S/*.c; do gcc $CF -c $f -o $B/obj/$(basename $f .c).o 2>/dev/null; done
O=$(ls $B/obj/*.o | grep -v -e /infil.o -e /main.o)
gcc $CF $D/ga_main.c $B/infil_g.c $O -lm -o $B/stock
gcc $CF $D/ga_main.c $B/infil_gf.c $O -lm -o $B/fixed
gcc $CF $D/ga_main.c $B/infil_gr.c $O -lm -o $B/ref
cp $D/ga_model.py $B/ && (cd $B && python3 ga_model.py)
cp engine/runoff/runoff_model.py $B/ && (cd $B && python3 runoff_model.py)
$B/stock $B/runoff_ga.inp $B/a.rpt $B/a.out $B/p_runoff.txt
$B/stock $B/ga_clay.inp $B/a.rpt $B/a.out $B/p_clay.txt
$B/stock $B/ga_pond.inp $B/a.rpt $B/a.out $B/p_pond.txt
echo "== Lean gaInfil against the engine (runoff_ga: every call; clay: every call; pond: every 10th call) =="
lake env lean --run $D/ga_check.lean $B/p_runoff.txt
lake env lean --run $D/ga_check.lean $B/p_clay.txt
lake env lean --run $D/ga_check.lean $B/p_pond.txt 10
echo "== Finding 9: pond seepage (10^6 ltr) by routing step, stock / fixed getF2 / 1e-13 reference =="
for rs in 5 9 10 12 15 20 30; do
  sed "s/^ROUTING_STEP 10/ROUTING_STEP $rs/" $B/ga_pond.inp > $B/pr.inp
  v=""; for e in stock fixed ref; do $B/$e $B/pr.inp $B/r.rpt $B/r.out; v="$v $(grep -a 'Exfiltration Loss' $B/r.rpt | awk '{print $5}')"
    [ $e = stock ] && c=$(grep -a -A14 'Flow Routing Continuity' $B/r.rpt | grep 'Continuity Error' | awk '{print $NF}'); done
  echo "routing step $rs s:$v   stock flow routing continuity error $c %"
done
for e in stock ref; do $B/$e $B/ga_clay.inp $B/r.rpt $B/r.out; echo "clay subcatchments, $e: infiltration $(grep -a 'Infiltration Loss' $B/r.rpt | awk '{print $NF}') mm"; done
