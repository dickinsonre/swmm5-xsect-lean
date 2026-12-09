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
