# PID test deck (SI: CMS, m). Constant 0.3 m3/s into a storage unit that drains
# through an orifice; a PID rule moves the orifice to hold the depth at 2 m
# (kp negative: closing the orifice raises the level).
#   python3 pid_model.py <out.inp> rule_step(hh:mm:ss) kp ki_min kd_min [variable_step 0/1/2]
# 2: the inflow (0.3, stepping to 0.5 m3/s every 4 h) arrives through a 20 m pipe and
#    VARIABLE_STEP 0.75 with a 20 s ROUTING_STEP, so the routing step does vary.
import sys
def make(path, rule_step, kp, ki, kd, var=0):
    L = ["[TITLE]", "PID timing", "", "[OPTIONS]", "FLOW_UNITS CMS", "FLOW_ROUTING DYNWAVE",
         "START_DATE 01/01/2026", "START_TIME 00:00:00", "REPORT_START_DATE 01/01/2026", "REPORT_START_TIME 00:00:00",
         "END_DATE 01/01/2026", "END_TIME 12:00:00", "REPORT_STEP 00:05:00", f"ROUTING_STEP {20 if var == 2 else 5}",
         f"VARIABLE_STEP {0.75 if var else 0}", "MINIMUM_STEP 0.5",
         f"RULE_STEP {rule_step}", "",
         "[STORAGE]", "UP  10  4  0.5  FUNCTIONAL  0  0  2000  0  0", ""] + ([
         "[JUNCTIONS]", "J0  14  2  0  0  0", "", "[CONDUITS]", "C0  J0  UP  20  0.013  0  0  0  0", ""] if var == 2 else []) + [
         "[OUTFALLS]", "OUT  9  FREE  NO", "",
         "[ORIFICES]", "R1  UP  OUT  SIDE  0  0.65  NO  0", "",
         "[XSECTIONS]", "R1  RECT_CLOSED  0.6  0.6  0  0"] + (["C0  CIRCULAR  0.6  0  0  0  1"] if var == 2 else []) + ["",
         "[INFLOWS]", ("J0  FLOW  WAVE  FLOW  1.0  1.0" if var == 2 else "UP  FLOW  \"\"  FLOW  1.0  1.0  0.3"), "",
         "[TIMESERIES]"] + [f"WAVE  {h}:00  {0.3 + 0.2 * ((h % 4) in (1, 2)):.2f}" for h in range(13)] + ["",
         "[CONTROLS]", "RULE PID1", "IF NODE UP DEPTH <> 2", f"THEN ORIFICE R1 SETTING = PID {kp} {ki} {kd}", "",
         "[REPORT]", "INPUT NO", "NODES NONE", "LINKS NONE", ""]
    open(path, "w").write("\n".join(L))
if __name__ == "__main__":
    a = sys.argv
    make(a[1], a[2], a[3], a[4], a[5], int(a[6]) if len(a) > 6 else 0)
