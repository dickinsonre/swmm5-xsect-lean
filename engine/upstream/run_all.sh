#!/bin/sh
# Run every engine suite against one SWMM source tree and save each output.
#   sh engine/upstream/run_all.sh <label> <swmm>/src/solver
L=$1; S=$2; O=engine/upstream/out/$L; mkdir -p $O
for d in benchmark climate controls culvert dynwave greenampt gwater hotstart inlets kinwave ledger lid massbal pumps quality regulators report runoff snow swale; do
  [ -f engine/$d/run.sh ] || continue
  timeout 1800 sh engine/$d/run.sh $S > $O/$d.txt 2>&1; echo "exit $?" >> $O/$d.txt
done
timeout 1800 sh engine/quality/bt_run.sh $S > $O/quality_bt.txt 2>&1; echo "exit $?" >> $O/quality_bt.txt
W=$(mktemp -d); mkdir -p $W/obj
CF="-O2 -fopenmp -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0 -I$S -I$S/include"
for f in $S/*.c; do gcc $CF -c $f -o $W/obj/$(basename $f .c).o 2>/dev/null; done
timeout 1800 sh engine/slot/run.sh $S $W/obj $W/slot > $O/slot.txt 2>&1; echo "exit $?" >> $O/slot.txt
timeout 1800 sh engine/usepa/run.sh $S $W/us > $O/usepa.txt 2>&1; echo "exit $?" >> $O/usepa.txt
echo done > $O/DONE
