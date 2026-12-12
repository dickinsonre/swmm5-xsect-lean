#!/bin/sh
# Reproduce open USEPA SWMM issues on stock EPA SWMM 5.2.4 with small decks.
# Usage: sh engine/usepa/run.sh <swmm-5.2.4>/src/solver <work_dir>
# Issues: https://github.com/USEPA/Stormwater-Management-Model/issues
# Decks named i<number>.inp; i207, i240A, i247, i248 are the issue authors' own
# decks copied from the issue text. The rest are ours, SI units where the
# issue allows it.
S=$1; W=$2; H=engine/usepa
mkdir -p $W/obj $W/r
CF="-O2 -fopenmp -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0 -I$S -I$S/include"
for f in $S/*.c; do gcc $CF -c $f -o $W/obj/$(basename $f .c).o 2>/dev/null; done
OBJ=$(ls $W/obj/*.o | grep -v /main.o)
gcc $CF engine/ledger/ledger_main.c $OBJ -lm -o $W/swmm
gcc $CF $H/clock_main.c $OBJ -lm -o $W/clock
gcc $CF $H/storage_main.c $OBJ -lm -o $W/stor
run() { $W/swmm $1 $W/r/$2.rpt $W/r/$2.out > /dev/null 2>&1; }
rpt() { grep -a "$2" $W/r/$1.rpt | head -${3:-1}; }

echo "#236 final routing interval overshoots the end"
$W/clock $H/i236.inp $W/r/clk.rpt $W/r/clk.out

echo "#227 storage_getDepth index/unit mix-up (depth -> volume -> depth)"
for u in CMS CFS; do python3 $H/storage_model.py $W/r/st$u.inp $u; printf "%s: " $u; $W/stor $W/r/st$u.inp $W/r/st$u.rpt $W/r/st$u.out; done

echo "#210 closed storage with a throttled outlet, EXTRAN vs SLOT"
for m in EXTRAN SLOT; do python3 $H/storoutlet_model.py $W/r/so$m.inp $m; run $W/r/so$m.inp so$m
  printf "%s: " $m; grep -a -A14 'Flow Routing Continuity' $W/r/so$m.rpt | grep -E 'External Outflow|Flooding|Continuity E' | awk '{printf "%s %s; ", $1, $NF}'; echo; done

echo "#216 seepage larger than inflow"
run $H/i216.inp i216; rpt i216 'Continuity Error' 2; rpt i216 'Exfiltration Loss'

echo "#238 outfall heads the nonconverging-node table; #247 SLOT + VARIABLE_STEP"
run $H/i247.inp i247; rpt i247 'Continuity Error' 2; rpt i247 'Not Converging'; grep -a -A3 'Most Frequent Nonconverging' $W/r/i247.rpt | grep -a 'Node'

echo "#240 adverse-slope conduit drawn uphill"
run $H/i240A.inp i240A; echo "A: $(rpt i240A 'Continuity Error' 2 | tail -1)"
run $H/i240B.inp i240B; echo "B: $(grep -a 'ERROR' $W/r/i240B.rpt)"

echo "#243 LID Final Storage is the start of the last step"
run $H/i243.inp i243; grep -a -A9 'LID Performance Summary' $W/r/i243.rpt | grep -a ' RB '

echo "#244 LID drain to its own subcatchment"
run $H/i244.inp i244; rpt i244 'Continuity Error' 1

echo "#207 no max-depth warning for a weir below a storage node"
run $H/i207.inp i207; grep -a 'WARNING' $W/r/i207.rpt

echo "#217/#218 zero transect roughness (T3 has n = 0, C2 uses it)"
run $H/i217.inp i217; grep -a 'ERROR' $W/r/i217.rpt; grep -a -A10 'Link Flow Summary' $W/r/i217.rpt | grep -a CHANNEL

echo "#229 subcatchment vs outfall pollutograph; #230 coverage over 100 %"
run $H/i229.inp i229; run $H/i230.inp i230
python3 - $W/r <<'P'
import sys; sys.path.insert(0, 'engine/common'); from swmmout import Out
d = sys.argv[1]
o = Out(d + '/i229.out')
print('#229 max |C subcatch - C outfall| = %.2f mg/L (mass in = mass out)' %
      max(abs(o.value(p, 'subcatch', 'S1', 8) - o.value(p, 'node', 'O1', 6)) for p in range(o.nper)))
o = Out(d + '/i230.out')
print('#230 two land uses at 100 %% each, EMC 10 mg/L each: runoff TSS = %.1f mg/L' %
      max(o.value(p, 'subcatch', 'S1', 8) for p in range(o.nper)))
P

echo "#248 submerged side orifice"
run $H/i248.inp i248
python3 - $W/r/i248.out <<'P'
import sys; sys.path.insert(0, 'engine/common'); from swmmout import Out
o = Out(sys.argv[1])
for p in (6, 7):
    print('t %3d s  head %.4f ft  flow %.4f cfs' % ((p + 1) * 20, o.value(p, 'node', 'S1', 0), o.value(p, 'link', 'OR1', 0)))
P

echo "#160 masonry shape tables vs integrated widths"
python3 $H/shape_tables.py $S/xsect.dat | tail -n +3

echo "#144 custom horizontal ellipse full area (xsect.c 1.2692 H^2) vs 0.8117 H W"
python3 -c "
for H,Wd in ((1.0,1.5),(1.0,2.0),(1.2,1.5)):
    print('H %.1f m  W %.1f m  SWMM %.3f m2  ACPA %.3f m2  ratio %.2f' % (H, Wd, 1.2692*H*H, 0.8117*H*Wd, 1.2692*H*H/(0.8117*H*Wd)))"

echo "#144 custom horizontal ellipse: Cross Section Summary, stock then the test fix (finding 35)"
python3 $H/i144_model.py $W/r/i144.inp
python3 $H/patch_ellipse.py $S $W
gcc $CF engine/ledger/ledger_main.c $W/xsect_144.c $(echo "$OBJ" | grep -v /xsect.o) -lm -o $W/swe
for e in swmm swe; do $W/$e $W/r/i144.inp $W/r/i144.rpt $W/r/i144.out > /dev/null 2>&1
  echo "-- $e (shape, depth, area, hyd. rad., width, barrels, full flow)"; grep -a -A12 'Cross Section Summary' $W/r/i144.rpt | grep -E '^ +(E1|E2|V1|V2|STD)'; done

echo "#206 curve number inter-event time with water held in depression storage (finding 36)"
python3 $H/patch_cn206.py $S $W
gcc $CF engine/ledger/ledger_main.c $W/infil_206.c $(echo "$OBJ" | grep -v /infil.o) -lm -o $W/swc
for cn in 90 80; do for ev in 0 3; do
  python3 $H/i206_model.py $W/r/i206.inp $ev; sed -i "s/^S1 80 0 2/S1 $cn 0 2/" $W/r/i206.inp
  for e in swmm swc; do $W/$e $W/r/i206.inp $W/r/i206.rpt $W/r/i206.out > /dev/null 2>&1
    python3 - $W/r/i206.out "$e CN $cn evap $ev mm/d" <<'P'
import sys; sys.path.insert(0, 'engine/common'); from swmmout import Out
o = Out(sys.argv[1]); n = o.nper
tot = lambda a, b: sum(o.value(p, 'subcatch', 'S1', 3) for p in range(a, b)) * 5 / 60
print('%s: storm 1 infiltration %.2f mm, storm 2 (6 days later) %.2f mm' % (sys.argv[2], tot(0, 864), tot(1728, n)))
P
  done; done; done

echo "#242 ponded inlet capture node (our SI deck from engine/inlets): stock, then the issue's suggested fix"
python3 engine/inlets/inlet_model.py $W/r/i242base.inp 0.02 P_BAR-50 1.5
python3 $H/patch_pond242.py $S $W
gcc $CF engine/ledger/ledger_main.c $W/dynwave_242.c $(echo "$OBJ" | grep -v /dynwave.o) -lm -o $W/swp
for ap in 0 500; do
  sed -e "s/^M1  17  3  0  0  0/M1  17  3  0  0  $ap/" -e 's/^P1  CIRCULAR  0.9/P1  CIRCULAR  0.3/' -e '/^\[OPTIONS\]/a ALLOW_PONDING YES' $W/r/i242base.inp > $W/r/i242.inp
  for e in swmm swp; do $W/$e $W/r/i242.inp $W/r/i242.rpt $W/r/i242.out > /dev/null 2>&1
    echo "$e Aponded $ap m2 (10^6 L): $(grep -a -A14 'Flow Routing Continuity' $W/r/i242.rpt | grep -E 'External Inflow|External Outflow|Flooding Loss|Final Stored|Continuity E' | awk '{printf "%s %s %s; ", $1, $2, $NF}')"; done
done
