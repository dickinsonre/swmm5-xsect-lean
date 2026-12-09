#!/bin/sh
# Stage 5a engine checks (water quality). Usage: sh engine/quality/run.sh <swmm>/src/solver   (EPA SWMM tag v5.2.4)
set -e
S=$1; D=engine/quality; B=$(mktemp -d); mkdir -p $B/obj
CF="-O2 -fopenmp -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0 -I$S -I$S/include"
python3 $D/patch_qual.py $S $B
for f in $S/*.c; do gcc $CF -c $f -o $B/obj/$(basename $f .c).o 2>/dev/null; done
O=$(ls $B/obj/*.o | grep -v -e /qualrout.o -e /main.o)
gcc $CF $D/q_main.c $B/qualrout_p.c $O -lm -o $B/qp
# the clay-lined pond of engine/greenampt with evaporation, seepage, TSS and a decaying BOD
cp engine/greenampt/ga_model.py $B/ && (cd $B && python3 ga_model.py)
python3 - $B <<'PY'
import sys; B = sys.argv[1]
s = open(B + "/ga_pond.inp").read()
s = s.replace("[STORAGE]", "[EVAPORATION]\nCONSTANT 6.0\n\n[POLLUTANTS]\nTSS  MG/L  0  0  0  0  NO\nBOD  MG/L  0  0  0  0.5  NO\n\n[STORAGE]")
s = s.replace('J1  FLOW  ""  FLOW  1.0  1.0  0.0035', 'J1  FLOW  ""  FLOW  1.0  1.0  0.0035\nJ1  TSS  ""  CONCEN  1.0  1.0  100\nJ1  BOD  ""  CONCEN  1.0  1.0  30')
s = s.replace("FUNCTIONAL  2000  0  0  0  0  300  0.5  0.30", "FUNCTIONAL  2000  0  0  0  1  300  0.5  0.30")
open(B + "/q.inp", "w").write(s)
PY
$B/qp $B/q.inp $B/q.rpt $B/q.out $B/qprobe.txt
echo "quality continuity error (TSS, BOD): $(grep -a -A18 'Quality Routing Continuity' $B/q.rpt | grep 'Continuity Error' | awk '{print $(NF-1), $NF}') %"
head -200000 $B/qprobe.txt > $B/qp200k.txt
echo "== Lean mixedQual / reactedQual against the first 200,000 engine calls =="
lake env lean --run $D/q_check.lean $B/qp200k.txt
