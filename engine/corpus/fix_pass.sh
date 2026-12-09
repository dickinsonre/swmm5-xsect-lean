#!/bin/sh
# Second pass: every model the stock engine ran (rc 0) through each fix engine.
#   sh fix_pass.sh <bin_dir> <work_dir> <corpus_root> [jobs]
BIN=$1; W=$2; ROOT=$3; J=${4:-2}
H=$(cd "$(dirname "$0")" && pwd)
for id in $(cd $W/r && grep -l '^0$' */stock.rc | xargs -n1 dirname | sort -n); do
  f=$(grep "^$id|" $W/ids.txt | cut -d'|' -f2-)
  for e in $(ls $BIN | grep -v '^stock$'); do echo "$e	$id	$f"; done
done | xargs -P $J -L 1 -d '\n' sh -c 'e=$(echo "$0" | cut -f1); id=$(echo "$0" | cut -f2); f=$(echo "$0" | cut -f3); sh '"$H"'/run_one.sh '"$BIN"'/$e "'"$ROOT"'/$f" '"$W"'/r/$id 120'
