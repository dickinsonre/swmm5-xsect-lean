#!/bin/sh
# Stage 6b engine checks (culverts). Usage: sh engine/culvert/run.sh <swmm>/src/solver   (EPA SWMM tag v5.2.4)
set -e
S=$1; D=engine/culvert; B=$(mktemp -d); mkdir -p $B/obj
CF="-O2 -fopenmp -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0 -I$S -I$S/include"
python3 $D/patch_culvert.py $S $B
for f in $S/*.c; do gcc $CF -c $f -o $B/obj/$(basename $f .c).o 2>/dev/null; done
O=$(ls $B/obj/*.o | grep -v -e /main.o -e /culvert.o)
gcc $CF engine/regulators/reg_main.c $B/obj/culvert.o $O -lm -o $B/stock
gcc $CF engine/regulators/reg_main.c $B/culvert_f.c $O -lm -o $B/fixed
echo "== Finding 14: mitered culvert (code 5, 0.9 m), headwater stock vs HDS-5 slope term =="
for sl in 0.005 0.02 0.05; do
  python3 $D/culvert_model.py $B/cv.inp 5 $sl
  $B/stock $B/cv.inp $B/a.rpt $B/a.out > $B/a.txt; $B/fixed $B/cv.inp $B/b.rpt $B/b.out > $B/b.txt
  python3 - $B $sl <<'PY'
import sys
B, sl = sys.argv[1], float(sys.argv[2])
a = [tuple(map(float, l.split())) for l in open(B + "/a.txt")]; b = [tuple(map(float, l.split())) for l in open(B + "/b.txt")]
hw = lambda rows, q: next(r[1] - 10 for r in rows if r[3] >= q)
print(f"slope {sl}: headwater at 1.5 m3/s {hw(a,1.5):.3f} m stock, {hw(b,1.5):.3f} m HDS-5 (difference {hw(a,1.5)-hw(b,1.5):.3f}, 6.3 S D = {6.3*sl*0.9:.3f}); peak {max(r[1] for r in a)-10:.3f} vs {max(r[1] for r in b)-10:.3f} m")
PY
done
echo "== Hand-calculated HDS-5 headwater against the engine, codes 1 (control), 5, 37, 46 =="
python3 $D/handcheck.py $B
