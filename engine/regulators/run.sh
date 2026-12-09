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
echo "== Finding 18: partly open V-notch weir, submerged, stock vs the 1.5 exponent for the centre =="
python3 $D/patch_weir.py $S $B
gcc $CF $D/reg_main.c $B/link_f.c $(ls $B/obj/*.o | grep -v -e /main.o -e /link.o) -lm -o $B/regw
for args in "1.0 0.25" "0.75 0.25" "0.6 0.3"; do
  python3 $D/vnotch_model.py $B/vn.inp $args
  $B/reg $B/vn.inp $B/a.rpt $B/a.out > $B/a.txt; $B/regw $B/vn.inp $B/b.rpt $B/b.out > $B/b.txt
  python3 - $B $args <<'PY'
import sys
B = sys.argv[1]
a = [tuple(map(float, l.split())) for l in open(B + "/a.txt")]; b = [tuple(map(float, l.split())) for l in open(B + "/b.txt")]
ra = next(r for r in a if r[1] >= 10.9); rb = next(r for r in b if r[1] >= 10.9)
print(f"setting {sys.argv[2]}, tailwater +{sys.argv[3]} m: at upstream 10.9 m flow {ra[3]:.4f} stock / {rb[3]:.4f} fixed m3/s ({100*(ra[3]/rb[3]-1):+.1f}%)")
PY
done
echo "== Finding 19: bottom orifice, tailwater above the crest; stock vs no Villemonte factor on top of head h1 - h2 =="
python3 $D/patch_orifice.py $S $B
gcc $CF $D/reg_main.c $B/link_o.c $(ls $B/obj/*.o | grep -v -e /main.o -e /link.o) -lm -o $B/rego
for tw in -0.5 0.2; do
  python3 $D/bottom_model.py $B/bo.inp $tw
  for e in reg rego; do $B/$e $B/bo.inp $B/a.rpt $B/a.out > $B/a.txt
    python3 - $B/a.txt $e $tw <<'PY'
import sys
r = [tuple(map(float, l.split())) for l in open(sys.argv[1])]
hc = 0.6 / 0.414 * 0.3 / 4
fl = sum(1 for a, b in zip(r, r[1:]) if (a[1] - a[2] < hc) != (b[1] - b[2] < hc))
near = [x for x in r if abs(x[1] - x[2] - hc) < 0.002]
print(f"tailwater {float(sys.argv[3]):+.1f} m, {'stock' if sys.argv[2] == 'reg' else 'no double factor'}: head crosses hCrit ({hc:.4f} m) {fl} times; {len(near)} s within 2 mm of it")
PY
  done
done
echo "== Roadway weir between two ponds (observation): flow once the levels meet =="
for s in PAVED GRAVEL; do
  python3 $D/roadway_model.py $B/rw.inp $s; $B/reg $B/rw.inp $B/rw.rpt $B/rw.out > $B/rw.txt
  python3 - $B/rw.txt $s <<'PY'
import sys
r = [tuple(map(float, l.split())) for l in open(sys.argv[1])]
late = [x for x in r if x[0] * 24 > 3]
flips = sum(1 for a, b in zip(late, late[1:]) if a[3] * b[3] < 0)
print(f"{sys.argv[2]}: after 3 h levels {late[-1][1]:.4f} / {late[-1][2]:.4f} m; flow sign changes {flips} of {len(late)} steps; largest |Q| {max(abs(x[3]) for x in late):.6f} m3/s")
PY
done
echo "== Finding 18 (reverse flow): side-flow weir run backwards; head on the reversed weir's upstream (DN) side at peak flow =="
for tw in -0.3 0.2 0.35; do
  python3 $D/sideflow_model.py $B/sf.inp $tw
  $B/reg $B/sf.inp $B/a.rpt $B/a.out > $B/a.txt; $B/regw $B/sf.inp $B/b.rpt $B/b.out > $B/b.txt
  python3 - $B $tw <<'PY'
import sys
B = sys.argv[1]
a = [tuple(map(float, l.split())) for l in open(B + "/a.txt")]; b = [tuple(map(float, l.split())) for l in open(B + "/b.txt")]
pa = min(a, key=lambda r: r[3]); pb = min(b, key=lambda r: r[3])
print(f"tailwater {float(sys.argv[2]):+.2f} m: peak reverse flow {pa[3]:.4f} stock / {pb[3]:.4f} fixed m3/s; head at DN {pa[2]:.4f} stock / {pb[2]:.4f} fixed m "
      f"(stock needs {1000*(pb[2]-pa[2]):.1f} mm less head to pass the same flow)")
PY
done
echo "== Outlet dqdh (observation): % of steps not converging, stock (outlets add no dq/dh) vs link_q.c (dq/dh from the rating) =="
python3 $D/patch_outlet.py $S $B
gcc $CF $D/../lid/lid_main.c $(ls $B/obj/*.o | grep -v /main.o) -lm -o $B/sw
gcc $CF $D/../lid/lid_main.c $B/link_q.c $(ls $B/obj/*.o | grep -v -e /main.o -e /link.o) -lm -o $B/swq
for args in "1.0 5" "1.0 20" "0.5 5" "0.5 10" "0.5 20" "0.3 5" "0.3 20"; do
  python3 $D/outlet_model.py $B/ou.inp $args
  $B/sw $B/ou.inp $B/a.rpt $B/a.out > /dev/null; $B/swq $B/ou.inp $B/b.rpt $B/b.out > /dev/null
  echo "coeff, step = $args: not converging $(grep -a 'Not Converging' $B/a.rpt | awk '{print $NF}') % stock, $(grep -a 'Not Converging' $B/b.rpt | awk '{print $NF}') % with dqdh"
done
