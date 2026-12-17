#!/bin/sh
# The findings check.py did not cover, run on SWMM5 stock and SWMM6 with decks that show
# the 5.2.4 symptom in the report: 15 (TIME premise between rule evaluations), 30
# (concentration treatment at a storage unit), 27 (RTK K <= 0 accepted), 2 (rect-triangular
# triangle taller than the section) and 10 (RDII resampling grid).
#   sh engine/swmm6/check2.sh <swmm5 stock> <swmm6>
S5=$1; S6=$2; E=engine; B=$(mktemp -d)
run() { (cd $B && timeout 300 $1 x.inp $2.rpt $2.out > /dev/null 2>&1); }
both() { run $S5 s5; run $S6 s6; }

echo "== 15: IF SIMULATION TIME = T, RULE_STEP vs T; control actions (s5 / s6) =="
for a in "0 0.1 5" "00:05:00 0.1 5" "00:05:00 0.25 5" "00:01:00 0.11 5"; do
  python3 $E/controls/ctl_model.py $B/x.inp $a; both
  echo "RULE_STEP/TIME/route $a: $(grep -a -c 'R1 setting changed' $B/s5.rpt) / $(grep -a -c 'R1 setting changed' $B/s6.rpt); warnings $(grep -a -c WARNING $B/s5.rpt) / $(grep -a -c WARNING $B/s6.rpt)"
done

echo "== 30: CONCEN treatment C = 0.25*TSS at a storage unit, 100 mg/L in; outfall TSS at the end (hand 25 mg/L) =="
for st in 5 30; do
  python3 $E/quality/bt_model.py $B/x.inp treat CONCEN $st; both
  for t in s5 s6; do printf "routing %s s, %s: outfall %s mg/L\n" $st $t \
    "$(grep -a -A200 '<<< Node OUT >>>' $B/$t.rpt | grep -a '01/03/2026 00:00' | awk '{print $NF}')"; done
done

echo "== 27: RTK with K = 0 and K = -0.5 (T 1 h, R 0.1); errors, warnings, RDII ratio (s5 / s6) =="
for K in 0 -0.5; do
  python3 $E/rdii/rdii_model.py $B/x.inp 1 $K 0.1 300 5 50 60; both
  for t in s5 s6; do echo "K=$K $t: errors $(grep -a -c 'ERROR' $B/$t.rpt) warnings $(grep -a -c WARNING $B/$t.rpt) $(grep -a 'RDII Ratio' $B/$t.rpt | tr -s ' ')"; done
done

echo "== 10: RDII from the same storm on a 60-min gage, T 0.75 h K 1 vs K 1.5 (limb 0.375 h sets the grid); RDII ratio s5 / s6 =="
for K in 1 1.5; do
  python3 $E/rdii/rdii_model.py $B/x.inp 0.75 $K 0.1 3600 60 50 360; both
  echo "K=$K: $(grep -a 'RDII Ratio' $B/s5.rpt | awk '{print $NF}') / $(grep -a 'RDII Ratio' $B/s6.rpt | awk '{print $NF}')"
done

echo "== 2: RECT_TRIANGULAR, height 1 m, triangle 1.5 m (taller than the section); errors and full area (s5 / s6) =="
python3 $E/rdii/rdii_model.py $B/x.inp 1 2 0.1 300 5 50 60
sed -i 's/^C1  CIRCULAR  0.6  0  0  0  1/C1  RECT_TRIANGULAR  1.0  2.0  1.5  0  1/' $B/x.inp; both
for t in s5 s6; do echo "$t: errors $(grep -a -c ERROR $B/$t.rpt); $(grep -a -A6 'Cross Section Summary' $B/$t.rpt | grep -a ' C1 ' | tr -s ' ')"; done
rm -rf $B
