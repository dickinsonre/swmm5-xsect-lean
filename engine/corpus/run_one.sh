#!/bin/sh
# Runs one model with one engine inside the model's own folder (so relative
# rain and interface files resolve), on one thread, with a time limit.
#   sh run_one.sh <engine> <model.inp> <result_dir> [seconds]
E=$1; I=$2; R=$3; T=${4:-60}
mkdir -p $R
n=$(basename $E)
cd "$(dirname "$I")" && OMP_NUM_THREADS=1 timeout $T $E "$(basename "$I")" $R/$n.rpt $R/$n.out > /dev/null 2>&1
echo $? > $R/$n.rc
