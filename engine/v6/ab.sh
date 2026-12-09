#!/bin/bash
# Paired stock-vs-variant timing: both builds run the same deck at the same time, one per core.
# usage: ab.sh <id> <deck.inp> <pairs> <binA> <binB> <outdir>
id=$1; inp=$2; pairs=$3; A=$4; B=$5; out=$6; mkdir -p "$out"; export OMP_NUM_THREADS=1
one(){ # tag bin rep
  ( TIMEFORMAT="%R %U %S"; time "$2" "$inp" "$out/$id.$1.$3.rpt" "$out/$id.$1.$3.out" > "$out/$id.$1.$3.log" 2>&1 ) 2> "$out/$id.$1.$3.time"
}
for p in $(seq 1 $pairs); do
  if [ $((p % 2)) -eq 1 ]; then one A "$A" $p & one B "$B" $p & else one B "$B" $p & one A "$A" $p & fi
  wait
  a=($(cat "$out/$id.A.$p.time")); b=($(cat "$out/$id.B.$p.time"))
  printf "%s pair %d: A real %.2f user %.2f | B real %.2f user %.2f | A/B user %.3f real %.3f\n" "$id" $p ${a[0]} ${a[1]} ${b[0]} ${b[1]} $(echo "${a[1]} / ${b[1]}" | bc -l) $(echo "${a[0]} / ${b[0]}" | bc -l)
done
