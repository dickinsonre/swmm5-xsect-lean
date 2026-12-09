#!/bin/bash
# usage: prof_run.sh "<id>|<abs inp path>|<note>"   env: BIN (sampling build), PROFDIR
id="${1%%|*}"; rest="${1#*|}"; inp="${rest%%|*}"; note="${rest#*|}"
d="$PROFDIR/$id"; mkdir -p "$d"; cd "$d" || exit 1
rm -f gmon.* 
s=$(date +%s.%N)
GMON_OUT_PREFIX="$d/gmon" "$BIN" "$inp" "$d/run.rpt" "$d/run.out" > "$d/run.log" 2>&1
rc=$?
e=$(date +%s.%N)
wall=$(echo "$e - $s" | bc)
g=$(ls "$d"/gmon.* 2>/dev/null | head -1)
if [ -n "$g" ]; then
  gprof -b -p "$BIN" "$g" > "$d/flat.txt" 2>/dev/null
  gprof -b -p -l "$BIN" "$g" > "$d/flat_lines.txt" 2>/dev/null
fi
echo "$id|$rc|$wall|$inp|$note" > "$d/meta.txt"
printf "%-26s rc=%s wall=%7.1fs  %s\n" "$id" "$rc" "$wall" "$(grep -m1 'Continuity Error' "$d/run.rpt" | tr -s ' ')"
