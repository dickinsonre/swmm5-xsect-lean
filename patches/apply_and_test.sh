#!/bin/sh
# Apply the whole series to a SWMM source tree and build one engine with every fix.
#   sh patches/apply_and_test.sh <tree with src/solver> <out_dir>
#   then, e.g.: sh engine/corpus/fix_pass.sh <bin dir holding it> ... (see engine/corpus)
T=$1; O=$2; P=$(cd "$(dirname "$0")" && pwd)
mkdir -p $O/obj
for p in $P/[0-9][0-9]-*.patch; do
  if (cd $T && patch -p1 -s --dry-run < $p > /dev/null 2>&1); then (cd $T && patch -p1 -s < $p); echo "applied $(basename $p)"
  else echo "SKIPPED $(basename $p) (does not apply; already fixed or code renamed)"; fi
done
S=$T/src/solver; CF="-O2 -fopenmp -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0 -I$S -I$S/include"
for f in $S/*.c; do gcc $CF -c $f -o $O/obj/$(basename $f .c).o || exit 1; done
gcc $CF $P/../engine/ledger/ledger_main.c $(ls $O/obj/*.o | grep -v /main.o) -lm -o $O/swmm_fixed && echo "built $O/swmm_fixed"
