#!/bin/sh
# Small-model corpus check: every fix, one at a time, against stock EPA SWMM
# 5.2.4 on the small models (< 300 KB) of the 1729 corpus folders OWA_EXTRAN,
# OWA_ROUTING, OpenSWMM_Engine_Test_Decks, Orifices, Pumps and LID.
# Usage: sh engine/corpus/run.sh <swmm>/src/solver <corpus_root> <work_dir>
#   corpus: https://github.com/SWMMBobSWMM6/1729-SWMM5-Models-2030
set -e
S=$1; ROOT=$2; W=$3; H=engine/corpus
mkdir -p $W/src $W/bin $W/obj $W/r
CF="-O2 -fopenmp -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0 -I$S -I$S/include"
for f in $S/*.c; do gcc $CF -c $f -o $W/obj/$(basename $f .c).o 2>/dev/null; done
for p in slot/patch_slot.py pumps/patch_pumps.py runoff/patch_runoff.py greenampt/patch_ga.py lid/patch_lid.py \
         culvert/patch_culvert.py inlets/patch_inlet.py controls/patch_pid.py regulators/patch_weir.py \
         regulators/patch_orifice.py rdii/patch_rdii.py kinwave/patch_kw.py snow/patch_snow.py pumps/patch_pump3.py swale/patch_swale.py usepa/patch_ellipse.py usepa/patch_cn206.py hotstart/patch_hs_gwflow.py; do
  python3 engine/$p $S $W/src > /dev/null; done
M=engine/ledger/ledger_main.c
gcc $CF $M $(ls $W/obj/*.o | grep -v /main.o) -lm -o $W/bin/stock
cp $W/bin/stock $W/bin/f00_null
while read name obj src; do
  gcc $CF $M $W/src/$src $(ls $W/obj/*.o | grep -v -e /main.o -e /$obj.o) -lm -o $W/bin/$name
done <<'LIST'
f05_slot dwflow dwflow_g.c
f06_pumps dynwave dynwave_p.c
f06a_pumps_firstcome dynwave dynwave_f.c
f08_evap subcatch subcatch_f.c
f09_greenampt infil infil_gf.c
f12_roof lidproc lidproc_f.c
f14_culvert culvert culvert_f.c
f16_grate inlet inlet_f.c
f17_pid routing routing_f.c
f18_weir link link_f.c
f19_orifice link link_o.c
f23_rdiimonth rdii rdii_m.c
f28_kwcap kinwave kinwave_f.c
f29_snowplow snow snow_f.c
f31_saginlet inlet inlet_s.c
f32_pump3dqdh link link_p3.c
f33_swale lidproc lidproc_s.c
f34_hsgw gwater gwater_hs.c
f35_ellipse xsect xsect_144.c
f36_cn206 infil infil_206.c
LIST
(cd "$ROOT" && find OWA_EXTRAN OWA_ROUTING OpenSWMM_Engine_Test_Decks Orifices Pumps LID -name "*.inp" -size -300k | sort) > $W/list.txt
sh $H/stock_pass.sh $W/bin $W/list.txt $W "$ROOT" 2
sh $H/fix_pass.sh $W/bin $W "$ROOT" 2
python3 $H/compare.py $W > $H/table.tsv
python3 $H/census.py $W "$ROOT" > $H/census.tsv
echo "models listed $(wc -l < $W/list.txt); ran under stock $(cd $W/r && grep -l '^0$' */stock.rc | wc -l)"
awk -F'\t' 'NR>1 {n[$3]++; if ($4 != "yes") c[$3]++} END {for (k in n) print k, c[k]+0, "of", n[k], "changed"}' $H/table.tsv | sort
