#!/bin/sh
# Stage 6c engine checks (control rule timing). Usage: sh engine/controls/run.sh <swmm>/src/solver   (EPA SWMM tag v5.2.4)
set -e
S=$1; D=engine/controls; B=$(mktemp -d); mkdir -p $B/obj
CF="-O2 -fopenmp -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0 -I$S -I$S/include"
for f in $S/*.c; do gcc $CF -c $f -o $B/obj/$(basename $f .c).o 2>/dev/null; done
gcc $CF engine/lid/lid_main.c $(ls $B/obj/*.o | grep -v /main.o) -lm -o $B/swmm
echo "== Finding 15: IF SIMULATION TIME = T at different rule steps =="
for args in "0 0.1 5" "00:05:00 0.1 5" "00:05:00 0.25 5" "00:01:00 0.1 5" "00:01:00 0.11 5"; do
  python3 $D/ctl_model.py $B/ct.inp $args; $B/swmm $B/ct.inp $B/ct.rpt $B/ct.out
  set -- $args
  echo "RULE_STEP $1, TIME = $2 h, routing $3 s: actions $(grep -a -c 'R1 setting changed' $B/ct.rpt) $(grep -a -m1 'R1 setting changed' $B/ct.rpt | tr -s ' ') warnings: $(grep -a -c WARNING $B/ct.rpt)"
done
echo "== Finding 17: PID (kp -0.5, ki 10 min) holding a pond at 2 m, by RULE_STEP; stock vs the rule-step time passed =="
python3 $D/patch_pid.py $S $B
gcc $CF $D/pid_main.c $(ls $B/obj/*.o | grep -v /main.o) -lm -o $B/pid
gcc $CF $D/pid_main.c $B/routing_f.c $(ls $B/obj/*.o | grep -v -e /main.o -e /routing.o) -lm -o $B/pidf
for rs in 0 00:01:00 00:05:00 00:15:00; do
  python3 $D/pid_model.py $B/pid.inp $rs -0.5 10 0
  for e in pid pidf; do $B/$e $B/pid.inp $B/p.rpt $B/p.out > $B/p.txt
    echo "RULE_STEP $rs, $e: $(python3 -c "
r = [tuple(map(float, l.split())) for l in open('$B/p.txt')]
t2 = next((x[0] for x in r if all(abs(y[1] - 2) < 0.02 for y in r if y[0] >= x[0])), None)
print('depth at 3 h %.3f m, at 12 h %.3f m; within 2 cm of 2 m for good from %s' % (r[179][1], r[-1][1], '%.2f h' % t2 if t2 else 'never'))")"
  done
done
echo "== Finding 17 with a derivative term (kd 0.5 min), fixed and variable routing steps =="
for vs in 0 1; do for rs in 0 00:05:00 00:15:00; do
  python3 $D/pid_model.py $B/pid.inp $rs -0.5 10 0.5 $vs
  for e in pid pidf; do $B/$e $B/pid.inp $B/p.rpt $B/p.out > $B/p.txt
    echo "variable step $vs, RULE_STEP $rs, $e: $(python3 -c "
r = [tuple(map(float, l.split())) for l in open('$B/p.txt')]
late = [x for x in r if x[0] >= 6]
print('6-12 h depth %.3f to %.3f m, setting %.2f to %.2f' % (min(x[1] for x in late), max(x[1] for x in late), min(x[2] for x in late), max(x[2] for x in late)))")"
  done
done; done
echo "== Finding 24: CLOCKTIME = 00:00:00 with a 7 s routing step, by start time =="
for st in 00:00:01 00:00:04; do for tgt in 00:00:00 12:00:00; do
  python3 $D/clock_model.py $B/ck.inp $st 7 $tgt; $B/swmm $B/ck.inp $B/ck.rpt $B/ck.out
  echo "start $st, CLOCKTIME = $tgt: actions $(grep -a -c 'R1 setting changed' $B/ck.rpt)"
done; done
echo "== Finding 17 with a routing step that varies (VARIABLE_STEP 0.75, 20 s, a 20 m inflow pipe; inflow 0.3 stepping to 0.5 m3/s) =="
for kd in 0 0.5; do for rs in 0 00:05:00 00:15:00; do
  python3 $D/pid_model.py $B/pid.inp $rs -0.5 10 $kd 2
  for e in pid pidf; do $B/$e $B/pid.inp $B/p.rpt $B/p.out > $B/p.txt
    echo "kd $kd, RULE_STEP $rs, $e: $(python3 -c "
r = [tuple(map(float, l.split())) for l in open('$B/p.txt')]
late = [x for x in r if x[0] >= 6]
print('6-12 h depth %.3f to %.3f m, setting %.2f to %.2f' % (min(x[1] for x in late), max(x[1] for x in late), min(x[2] for x in late), max(x[2] for x in late)))"); routing step min/avg/max $(grep -a -A6 'Routing Time Step Summary' $B/p.rpt | grep -E 'Minimum|Average Time|Maximum' | awk '{print $(NF-1)}' | tr '\n' ' ')s"
  done
done; done
