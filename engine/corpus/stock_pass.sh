#!/bin/sh
# First pass: every listed model through the stock engine (60 s limit).
#   sh stock_pass.sh <bin_dir> <list> <work_dir> <corpus_root> [jobs]
BIN=$1; L=$2; W=$3; ROOT=$4; J=${5:-4}
H=$(cd "$(dirname "$0")" && pwd)
n=0
while read f; do n=$((n+1)); echo "$n|$f"; done < $L > $W/ids.txt
cut -d'|' -f1,2 $W/ids.txt | tr '|' '\t' | xargs -P $J -L 1 -d '\n' sh -c 'id=$(echo "$0" | cut -f1); f=$(echo "$0" | cut -f2); start=$(date +%s.%N); sh '"$H"'/run_one.sh '"$BIN"'/stock "'"$ROOT"'/$f" '"$W"'/r/$id 60; end=$(date +%s.%N); echo "$end - $start" | bc > '"$W"'/r/$id/stock.sec'
