# CLOCKTIME across midnight (SI). Same pond and orifice as ctl_model.py; the
# run starts at a given clock time with a fixed routing step, so the routing
# times may or may not land within half a step after a target clock time.
#   python3 clock_model.py <out.inp> start_hh:mm:ss routing_step_s target_clocktime
import sys
def make(path, start, route, target):
    L = ["[TITLE]", "clock time rule", "", "[OPTIONS]", "FLOW_UNITS CMS", "FLOW_ROUTING DYNWAVE",
         "START_DATE 01/01/2026", f"START_TIME {start}", "REPORT_START_DATE 01/01/2026", f"REPORT_START_TIME {start}",
         "END_DATE 01/02/2026", "END_TIME 01:00:00", "REPORT_STEP 00:05:00", f"ROUTING_STEP {route}", "VARIABLE_STEP 0", "",
         "[STORAGE]", "UP  10  4  3  FUNCTIONAL  0  0  2000  0  0", "", "[OUTFALLS]", "OUT  9  FREE  NO", "",
         "[ORIFICES]", "R1  UP  OUT  SIDE  0  0.65  NO  0", "", "[XSECTIONS]", "R1  CIRCULAR  0.3  0  0  0", "",
         "[CONTROLS]", "RULE R_CLOCK", f"IF SIMULATION CLOCKTIME = {target}", "THEN ORIFICE R1 SETTING = 0.5", "",
         "[REPORT]", "INPUT NO", "CONTROLS YES", "NODES NONE", "LINKS NONE", ""]
    open(path, "w").write("\n".join(L))
if __name__ == "__main__":
    a = sys.argv
    make(a[1], a[2], a[3], a[4])
