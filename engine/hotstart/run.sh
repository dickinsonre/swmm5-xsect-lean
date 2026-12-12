#!/bin/sh
# Hotstart restart against a continuous run. Usage: sh engine/hotstart/run.sh <swmm>/src/solver   (EPA SWMM tag v5.2.4)
# Day 1 is run with SAVE HOTSTART; day 2 is run from that file; both are
# compared period by period with one continuous 2-day run. The restart lands
# mid-storm with the pond rising.
set -e
S=$1; D=engine/hotstart; B=$(mktemp -d); mkdir -p $B/obj
CF="-O2 -fopenmp -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0 -I$S -I$S/include"
for f in $S/*.c; do gcc $CF -c $f -o $B/obj/$(basename $f .c).o 2>/dev/null; done
gcc $CF engine/ledger/ledger_main.c $(ls $B/obj/*.o | grep -v /main.o) -lm -o $B/swmm
python3 $D/hs_model.py $B/full.inp 1 3 NONE x
python3 $D/hs_model.py $B/a.inp 1 2 SAVE $B/h.hsf
python3 $D/hs_model.py $B/b.inp 2 3 USE $B/h.hsf
for f in full a b; do $B/swmm $B/$f.inp $B/$f.rpt $B/$f.out > /dev/null; done
echo "== day 2 restarted from the day 1 hotstart file, against the continuous run (5-minute periods) =="
python3 $D/hs_compare.py $B/full.out $B/b.out 288
echo "== how long each quality difference above 0.001 mg/L lasts =="
python3 - $B <<'PY'
import sys, os
sys.path.insert(0, "engine/common"); from swmmout import Out
F = Out(sys.argv[1] + "/full.out"); R = Out(sys.argv[1] + "/b.out")
for kind, v in (("node", 6), ("link", 5)):
    for n in R.names[kind]:
        d = [abs(F.value(288 + k, kind, n, v) - R.value(k, kind, n, v)) for k in range(R.nper)]
        print(f"{kind} {n}: max {max(d):.4g} mg/L, periods above 0.001: {sum(x > 1e-3 for x in d)} of {len(d)}")
PY
echo "== Experiments on the cause (not fixes): routing states as doubles; plus node inflow/outflow; plus conduit q1, q2, a1, a2 and volume =="
python3 $D/patch_hs_double.py $S $B; python3 $D/patch_hs_more.py $S $B
O="$(ls $B/obj/*.o | grep -v /main.o)"
gcc $CF engine/ledger/ledger_main.c $B/hotstart_d.c $(echo "$O" | grep -v /hotstart.o) -lm -o $B/swd
gcc $CF engine/ledger/ledger_main.c $B/hotstart_n.c $(echo "$O" | grep -v /hotstart.o) -lm -o $B/swn
gcc $CF engine/ledger/ledger_main.c $B/hotstart_c.c $B/flowrout_c.c $(echo "$O" | grep -v -e /hotstart.o -e /flowrout.o) -lm -o $B/swc
for e in swd swn swc; do
  for f in full a b; do $B/$e $B/$f.inp $B/$f.rpt $B/$f.out > /dev/null; done
  echo "-- $e:"; python3 $D/hs_compare.py $B/full.out $B/b.out 288 | grep -E "node     depth|node     volume|link     TSS"
done
echo "== Finding 34: the two lost states. gw: restore gw->newFlow too; x: also carry dynwave's Xnode oldSurfArea (side file) =="
python3 $D/patch_hs_gwflow.py $S $B; python3 $D/patch_hs_oldsurf.py $S $B
gcc $CF engine/ledger/ledger_main.c $B/gwater_hs.c $(echo "$O" | grep -v /gwater.o) -lm -o $B/swg
gcc $CF engine/ledger/ledger_main.c $B/gwater_hs.c $B/dynwave_x.c $(echo "$O" | grep -v -e /gwater.o -e /dynwave.o) -lm -o $B/swgx
for f in full a b; do $B/swg $B/$f.inp $B/$f.rpt $B/$f.out > /dev/null; done
echo "-- gw fix only:"; python3 $D/hs_compare.py $B/full.out $B/b.out 288 | grep -v identical
$B/swgx $B/full.inp $B/full.rpt $B/full.out > /dev/null
HSX_OUT=$B/x.bin $B/swgx $B/a.inp $B/a.rpt $B/a.out > /dev/null
HSX_IN=$B/x.bin $B/swgx $B/b.inp $B/b.rpt $B/b.out > /dev/null
echo "-- gw fix + oldSurfArea carried:"; python3 $D/hs_compare.py $B/full.out $B/b.out 288 | grep -v identical
echo "== Water lost per restart: day-2 outfall volume, restart minus continuous (m3) =="
for w in 00:01:00 00:15:00; do
  for f in full a b; do sed -i "s/^WET_STEP.*/WET_STEP $w/" $B/$f.inp; done
  for e in swmm swg; do
    for f in full a b; do $B/$e $B/$f.inp $B/$f.rpt $B/$f.out > /dev/null; done
    python3 - $B $w $e <<'PY'
import sys; sys.path.insert(0, "engine/common"); from swmmout import Out
B, w, e = sys.argv[1:4]; F = Out(B + "/full.out"); R = Out(B + "/b.out")
vf = sum(F.value(288 + k, "node", "OUT", 4) for k in range(R.nper)) * 300
vr = sum(R.value(k, "node", "OUT", 4) for k in range(R.nper)) * 300
print(f"wet step {w} {'stock' if e == 'swmm' else 'gw fix'}: {vr - vf:+.2f} m3 of {vf:.1f}")
PY
  done
done
echo "== USEPA #140 (closed, fixed on develop, still in the 5.2.4 release): two pollutants =="
for f in full a b; do sed -i "s/^WET_STEP.*/WET_STEP 00:01:00/" $B/$f.inp; python3 - $B/$f.inp <<'PY'
import sys; p = sys.argv[1]; s = open(p).read()
s = s.replace("TSS  MG/L  0  0  0  0.05  NO  *  0  0  0", "TSS  MG/L  0  0  0  0.05  NO  *  0  0  0\nCOD  MG/L  0  0  0  0  NO  *  0  0  0")
s = s.replace("URBAN  TSS  SAT  50  0  2  AREA", "URBAN  TSS  SAT  50  0  2  AREA\nURBAN  COD  SAT  20  0  2  AREA")
s = s.replace("URBAN  TSS  EXP  0.1  1.5  0  0", "URBAN  TSS  EXP  0.1  1.5  0  0\nURBAN  COD  EXP  0.1  1.5  0  0")
open(p, "w").write(s)
PY
done
python3 engine/usepa/patch_hs140.py $S $B
gcc $CF engine/ledger/ledger_main.c $B/hotstart_140.c $(echo "$O" | grep -v /hotstart.o) -lm -o $B/sw140
for e in swmm sw140; do
  for f in full a b; do $B/$e $B/$f.inp $B/$f.rpt $B/$f.out > /dev/null; done
  echo "-- $e:"; python3 $D/hs_compare.py $B/full.out $B/b.out 288 | grep -E "subcatch runoff|node     depth"
done
