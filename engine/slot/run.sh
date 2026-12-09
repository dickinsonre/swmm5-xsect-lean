#!/bin/sh
# Finding 5 network check: Preissmann slot area above the crown.
#   stock       dwflow.c  area = aFull + (y - yFull) * wSlot(y)
#   integrated  dwflow_f.c area = aFull + integral of wSlot from yFull to y
#   storage     dwflow_g.c integrated area for conduit volume only; momentum
#               uses areas capped at aFull (the commented-out line in
#               dwflow.c, "aMid = MIN(aMid, xsect->aFull)", taken further)
# usage: sh run.sh <swmm-src/solver> <obj-dir-with-stock-objects> <work-dir>
set -e
S=$1; O=$2; B=$3
CF="-O2 -fopenmp -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0 -I$S -I$S/include"
H=$(dirname $0)
python3 $H/patch_slot.py $S $B
OBJ=$(ls $O/*.o | grep -v -e /main.o -e /dwflow.o)
gcc $CF $H/../lid/lid_main.c $S/dwflow.c $OBJ -lm -o $B/sw_stock
gcc $CF $H/../lid/lid_main.c $B/dwflow_f.c $OBJ -lm -o $B/sw_int
gcc $CF $H/../lid/lid_main.c $B/dwflow_g.c $OBJ -lm -o $B/sw_sto
for q in 0.25 0.35; do for st in 1 5 15; do
  python3 $H/slot_model.py $B/sl.inp EXTRAN $st $q 8; echo "Q $q step $st EXTRAN      : $(sh $H/slot_check.sh $B/sw_stock $B/sl.inp $B)"
  python3 $H/slot_model.py $B/sl.inp SLOT $st $q 8
  echo "Q $q step $st SLOT stock  : $(sh $H/slot_check.sh $B/sw_stock $B/sl.inp $B)"
  echo "Q $q step $st SLOT integr : $(sh $H/slot_check.sh $B/sw_int $B/sl.inp $B)"
  echo "Q $q step $st SLOT storage: $(sh $H/slot_check.sh $B/sw_sto $B/sl.inp $B)"
done; done
for st in 1 5 15; do
  python3 $H/slot_model.py $B/sl.inp EXTRAN $st 0.5 1.6; echo "Q 0.5 rim 1.6 m step $st EXTRAN      : $(sh $H/slot_check.sh $B/sw_stock $B/sl.inp $B)"
  python3 $H/slot_model.py $B/sl.inp SLOT $st 0.5 1.6
  echo "Q 0.5 rim 1.6 m step $st SLOT stock  : $(sh $H/slot_check.sh $B/sw_stock $B/sl.inp $B)"
  echo "Q 0.5 rim 1.6 m step $st SLOT integr : $(sh $H/slot_check.sh $B/sw_int $B/sl.inp $B)"
  echo "Q 0.5 rim 1.6 m step $st SLOT storage: $(sh $H/slot_check.sh $B/sw_sto $B/sl.inp $B)"
done
python3 -c "
import math
for Q in (0.25, 0.35):
    D=0.6; A=math.pi*D*D/4; R=D/4; n=0.013
    print('hand: Q %.2f full 0.6 m pipe, friction drop per 100 m = %.3f m' % (Q, 100*(n*Q/(A*R**(2/3)))**2))"
