#!/bin/sh
# Stage 6a engine checks (orifices and weirs). Usage: sh engine/regulators/run.sh <swmm>/src/solver   (EPA SWMM tag v5.2.4)
set -e
S=$1; D=engine/regulators; B=$(mktemp -d); mkdir -p $B/obj
CF="-O2 -fopenmp -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0 -I$S -I$S/include"
for f in $S/*.c; do gcc $CF -c $f -o $B/obj/$(basename $f .c).o 2>/dev/null; done
gcc $CF $D/reg_main.c $(ls $B/obj/*.o | grep -v /main.o) -lm -o $B/reg
echo "== Finding 13: upstream level rising through the crown, 1 s steps, 12 h =="
for k in ORIFICE WEIR; do for tw in 0.15 -0.3; do
  python3 $D/reg_model.py $B/r.inp $k $tw
  $B/reg $B/r.inp $B/r.rpt $B/r.out > $B/r.txt
  python3 - $B/r.txt $k $tw <<'PY'
import sys
rows = [tuple(map(float, l.split())) for l in open(sys.argv[1])]
crown = 10.9
i = next(i for i, r in enumerate(rows) if r[1] >= crown)
near = [r for r in rows if abs(r[1] - crown) < 0.002]
flips = sum(1 for a, b in zip(rows, rows[1:]) if (a[1] < crown) != (b[1] < crown))
print(f"{sys.argv[2]:8s} tailwater set {float(sys.argv[3]):+.2f} m from crest: h2 at first crossing {rows[i][2]:.3f} m (crest 10.5); "
      f"{len(near)} s within 2 mm of the crown; crown crossed {flips} times; flow there {min(r[3] for r in near):.4f} to {max(r[3] for r in near):.4f} m3/s")
PY
done; done
