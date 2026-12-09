#!/bin/sh
# Engine checks for SwmmDynwave. Usage: sh run.sh <swmm>/src/solver   (EPA SWMM tag v5.2.4)
# Run from the repository root. -D_FORTIFY_SOURCE=0 is needed because of finding 4 in the README.
set -e
S=$1; D=engine/dynwave; B=$(mktemp -d)
CF="-O2 -fopenmp -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0 -I$S -I$S/include"
python3 $D/instrument.py $S $B
mkdir -p $B/obj
for f in $S/*.c; do gcc $CF -c $f -o $B/obj/$(basename $f .c).o 2>/dev/null; done
gcc $CF $D/dump.c $B/obj/*.o -lm -o $B/dump 2>/dev/null
OBJ_P=$(ls $B/obj/*.o | grep -v -e /dwflow.o -e /dynwave.o -e /node.o)
gcc $CF $D/probe_main.c $B/dwflow_p.c $B/dynwave_p.c $B/node_p.c $OBJ_P -lm -o $B/probe
OBJ_C=$(ls $B/obj/*.o | grep -v -e /dwflow.o -e /dynwave.o)
cp $D/gen.py $B/ && (cd $B && python3 gen.py)
echo "== order of loops: thread count, node order, link order =="
for f in $B/*.inp; do n=${f%.inp}; OMP_NUM_THREADS=8 $B/dump $f $n.rpt $n.out > $n.txt; done
for t in grid free chain; do for v in threads nodes links; do
  echo "$t $v: $(python3 $D/compare_runs.py $B/${t}_base.txt $B/${t}_$v.txt)"; done; done
echo "grid links, variable step: $(python3 $D/compare_runs.py $B/grid_base_varstep.txt $B/grid_links_varstep.txt)"
echo "grid with local losses, links: $(python3 $D/compare_runs.py $B/loss_base.txt $B/loss_links.txt)"
echo "== Lean momentum and junctionDepth against the engine =="
for t in grid free grid_base_varstep loss; do
  f=$B/${t}_base.inp; [ -f $f ] || f=$B/$t.inp
  $B/probe $f $B/p.rpt $B/p.out $B/probe_$t.txt
  python3 $D/to_rat.py $B/probe_$t.txt $B/probe_$t.rat
  echo "$t:"; lake env lean --run $D/check_engine.lean $B/probe_$t.rat
done
echo "== Bounds.lean signs, counted over every call in the engine =="
python3 $D/count_signs.py $S $B
gcc $CF $D/count_main.c $B/dwflow_c.c $B/dynwave_c.c $OBJ_C -lm -o $B/counts 2>/dev/null
for t in grid_base free_base chain_base grid_base_varstep loss_base; do echo "$t:"; $B/counts $B/$t.inp $B/c.rpt $B/c.out; done
echo "== slot method: order, Lean vs engine, signs =="
for v in threads nodes links; do echo "slot $v: $(python3 $D/compare_runs.py $B/slot_base.txt $B/slot_$v.txt)"; done
$B/probe $B/slot_base.inp $B/p.rpt $B/p.out $B/probe_slot.txt
python3 $D/to_rat.py $B/probe_slot.txt $B/probe_slot.rat
echo "slot:"; lake env lean --run $D/check_engine.lean $B/probe_slot.rat
echo "slot (counts):"; $B/counts $B/slot_base.inp $B/c.rpt $B/c.out
python3 $D/slot_area.py $B/probe_slot.txt
echo "== two pumps, one wet well =="
cp $D/pumps.py $B/ && (cd $B && python3 pumps.py)
for f in $B/pumps_*.inp; do n=${f%.inp}; OMP_NUM_THREADS=8 $B/dump $f $n.rpt $n.out > $n.txt; done
python3 $D/pump_summary.py $B
echo "== every node type: storage, ponding, outfall types (setNodeDepth and outfallDepth vs engine) =="
cp $D/nodes.py $B/ && (cd $B && python3 nodes.py)
for f in node_store_pond node_fixed node_normal node_store_slot; do
  $B/probe $B/$f.inp $B/p.rpt $B/p.out $B/$f.ptxt
  python3 $D/to_rat.py $B/$f.ptxt $B/$f.rat
  echo "$f:"; lake env lean --run $D/check_engine.lean $B/$f.rat | grep -E "setNodeDepth|outfallDepth"
done
echo "== kinematic wave and steady flow: conduit lines shuffled =="
cp $D/kwtree.py $B/ && (cd $B && python3 kwtree.py)
for f in $B/tree_*.inp; do n=${f%.inp}; $B/dump $f $n.rpt $n.out > $n.txt; done
for t in kw sf; do for v in links links2; do echo "$t $v: $(python3 $D/compare_runs.py $B/tree_${t}_base.txt $B/tree_${t}_$v.txt)"; done; done
echo "== first variable step with MINIMUM_STEP 0.0015 =="
(cd $B && python3 -c "
import gen, re
gen.make('vs.inp', varstep=0.75)
t = open('vs.inp').read().replace('VARIABLE_STEP 0.75', 'VARIABLE_STEP 0.75\nMINIMUM_STEP 0.0015')
t = re.sub(r'^(H00\s+\S+\s+\S+\s+)\S+', r'\g<1>2', t, flags=re.M).replace('END_TIME 03:00:00', 'END_TIME 00:30:00')
open('vs_min.inp', 'w').write(t)")
$B/dump $B/vs_min.inp $B/vs_min.rpt $B/vs_min.out > $B/vs_min.txt
python3 -c "
ts=[float.fromhex(l.split()[2]) for l in open('$B/vs_min.txt') if l.startswith('S ')]
print('first step %.4f s; smallest step %.4f s' % (ts[0]*86400, min((b-a)*86400 for a,b in zip(ts[:-1], ts[1:]) if b > a)))"
grep -a "Minimum Time Step" $B/vs_min.rpt
