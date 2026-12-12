#!/bin/sh
# Second pass for the suites that also compare Lean with the engine (need lake) and slot.
L=$1; S=$2; O=engine/upstream/out/$L
export PATH=/home/claude/tools/lean-4.24.0-linux/bin:$PATH
for d in benchmark dynwave greenampt quality runoff snow; do
  timeout 2400 sh engine/$d/run.sh $S > $O/$d.txt 2>&1; echo "exit $?" >> $O/$d.txt
done
W=$(mktemp -d); mkdir -p $W/obj $W/slot
CF="-O2 -fopenmp -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0 -I$S -I$S/include"
for f in $S/*.c; do gcc $CF -c $f -o $W/obj/$(basename $f .c).o 2>/dev/null; done
timeout 1800 sh engine/slot/run.sh $S $W/obj $W/slot > $O/slot.txt 2>&1; echo "exit $?" >> $O/slot.txt
echo done > $O/DONE2
